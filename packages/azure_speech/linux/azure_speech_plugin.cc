#include "include/azure_speech/azure_speech_plugin.h"

#include <flutter_linux/flutter_linux.h>
#include <gtk/gtk.h>

#include <algorithm>
#include <atomic>
#include <chrono>
#include <condition_variable>
#include <cstdint>
#include <deque>
#include <exception>
#include <functional>
#include <future>
#include <memory>
#include <mutex>
#include <sstream>
#include <string>
#include <thread>
#include <vector>

#include <speechapi_cxx.h>

using Microsoft::CognitiveServices::Speech::CancellationDetails;
using Microsoft::CognitiveServices::Speech::PronunciationAssessmentConfig;
using Microsoft::CognitiveServices::Speech::PronunciationAssessmentGradingSystem;
using Microsoft::CognitiveServices::Speech::PronunciationAssessmentGranularity;
using Microsoft::CognitiveServices::Speech::PropertyId;
using Microsoft::CognitiveServices::Speech::ResultReason;
using Microsoft::CognitiveServices::Speech::SpeechConfig;
using Microsoft::CognitiveServices::Speech::SpeechRecognizer;
using Microsoft::CognitiveServices::Speech::SpeechSynthesisCancellationDetails;
using Microsoft::CognitiveServices::Speech::SpeechSynthesisWordBoundaryEventArgs;
using Microsoft::CognitiveServices::Speech::SpeechSynthesizer;
using Microsoft::CognitiveServices::Speech::Audio::AudioConfig;
using Microsoft::CognitiveServices::Speech::Audio::AudioOutputStream;

#define AZURE_SPEECH_PLUGIN(obj)                                     \
  (G_TYPE_CHECK_INSTANCE_CAST((obj), azure_speech_plugin_get_type(), \
                              AzureSpeechPlugin))

namespace {

constexpr size_t kMaxWorkers = 4;
constexpr size_t kMaxPendingTasks = 16;
constexpr auto kOperationTimeout = std::chrono::seconds(55);
constexpr auto kPollSlice = std::chrono::milliseconds(100);

gboolean UnrefCallsOnMainThread(gpointer data) {
  std::unique_ptr<std::vector<FlMethodCall*>> calls(
      static_cast<std::vector<FlMethodCall*>*>(data));
  for (FlMethodCall* call : *calls) {
    g_object_unref(call);
  }
  return G_SOURCE_REMOVE;
}

struct QueuedTask {
  FlMethodCall* call = nullptr;
  std::function<void()> run;
};

struct PluginState {
  std::mutex mutex;
  std::condition_variable cv;
  std::deque<QueuedTask> queue;
  size_t active_workers = 0;
  std::vector<std::thread> workers;
  std::atomic<bool> alive{true};
  std::atomic<bool> shutdown{false};

  ~PluginState() { Shutdown(); }

  bool Enqueue(FlMethodCall* call, std::function<void()> run) {
    std::lock_guard<std::mutex> lock(mutex);
    if (shutdown.load() || queue.size() >= kMaxPendingTasks) {
      return false;
    }
    queue.push_back(QueuedTask{call, std::move(run)});
    if (workers.size() < kMaxWorkers &&
        (active_workers + queue.size()) > workers.size()) {
      workers.emplace_back([this]() { WorkerLoop(); });
    }
    cv.notify_one();
    return true;
  }

  void Shutdown() {
    alive.store(false);
    std::vector<std::thread> to_join;
    std::vector<FlMethodCall*> discarded_calls;
    {
      std::lock_guard<std::mutex> lock(mutex);
      if (shutdown.exchange(true)) return;
      discarded_calls.reserve(queue.size());
      for (auto& entry : queue) {
        if (entry.call != nullptr) {
          discarded_calls.push_back(entry.call);
        }
      }
      queue.clear();
      to_join = std::move(workers);
    }
    cv.notify_all();
    for (auto& worker : to_join) {
      if (worker.joinable()) worker.join();
    }
    // Unref discarded FlMethodCall* instances on the GTK main thread so queued
    // args (credentials/transcripts) never leak on plugin teardown.
    if (!discarded_calls.empty()) {
      if (g_main_context_is_owner(g_main_context_default())) {
        for (FlMethodCall* call : discarded_calls) {
          g_object_unref(call);
        }
      } else {
        auto* pending =
            new std::vector<FlMethodCall*>(std::move(discarded_calls));
        g_idle_add(UnrefCallsOnMainThread, pending);
      }
    }
  }

 private:
  void WorkerLoop() {
    while (true) {
      std::function<void()> task;
      {
        std::unique_lock<std::mutex> lock(mutex);
        cv.wait(lock, [this]() { return shutdown.load() || !queue.empty(); });
        if (shutdown.load() && queue.empty()) return;
        task = std::move(queue.front().run);
        queue.pop_front();
        active_workers++;
      }
      task();
      {
        std::lock_guard<std::mutex> lock(mutex);
        active_workers--;
      }
    }
  }
};

struct WordBoundary {
  std::string text;
  int64_t audio_offset;
  int64_t duration_ticks;
};

struct Outcome {
  bool ok = false;
  bool is_binary_synthesis = false;
  std::string payload;
  std::vector<uint8_t> audio;
  std::vector<WordBoundary> word_boundaries;
  std::string code;
  std::string message;
};

Outcome SuccessText(std::string payload) {
  Outcome out;
  out.ok = true;
  out.payload = std::move(payload);
  return out;
}

Outcome SuccessSynthesis(std::vector<uint8_t> audio,
                         std::vector<WordBoundary> word_boundaries) {
  Outcome out;
  out.ok = true;
  out.is_binary_synthesis = true;
  out.audio = std::move(audio);
  out.word_boundaries = std::move(word_boundaries);
  return out;
}

Outcome Failure(std::string code, std::string message) {
  Outcome out;
  out.code = std::move(code);
  out.message = std::move(message);
  return out;
}

// Plain C++ snapshot extracted on the GTK main thread so FlValue* is never
// touched or unreffed from a worker thread.
struct ParsedArgs {
  std::string audio_path;
  std::string reference_text;
  std::string text;
  std::string language;
  std::string subscription_key;
  std::string token;
  std::string region;
  std::string voice;
  std::string granularity;
  std::string phoneme_alphabet;
  bool enable_prosody = true;
  bool enable_miscue = true;
  int nbest_phoneme_count = 1;
};

std::string ReadString(FlValue* map, const char* key) {
  FlValue* v = fl_value_lookup_string(map, key);
  if (v == nullptr || fl_value_get_type(v) != FL_VALUE_TYPE_STRING) {
    return {};
  }
  return fl_value_get_string(v);
}

bool ReadBool(FlValue* map, const char* key, bool def) {
  FlValue* v = fl_value_lookup_string(map, key);
  if (v == nullptr || fl_value_get_type(v) != FL_VALUE_TYPE_BOOL) {
    return def;
  }
  return fl_value_get_bool(v);
}

int ReadInt(FlValue* map, const char* key, int def) {
  FlValue* v = fl_value_lookup_string(map, key);
  if (v == nullptr || fl_value_get_type(v) != FL_VALUE_TYPE_INT) {
    return def;
  }
  return static_cast<int>(fl_value_get_int(v));
}

ParsedArgs ParseArgsOnMainThread(FlValue* map) {
  ParsedArgs out;
  out.audio_path = ReadString(map, "audioPath");
  out.reference_text = ReadString(map, "referenceText");
  out.text = ReadString(map, "text");
  out.language = ReadString(map, "language");
  out.subscription_key = ReadString(map, "subscriptionKey");
  out.token = ReadString(map, "token");
  out.region = ReadString(map, "region");
  out.voice = ReadString(map, "voice");
  out.granularity = ReadString(map, "granularity");
  out.phoneme_alphabet = ReadString(map, "phonemeAlphabet");
  out.enable_prosody = ReadBool(map, "enableProsody", true);
  out.enable_miscue = ReadBool(map, "enableMiscue", true);
  out.nbest_phoneme_count = std::max(0, ReadInt(map, "nbestPhonemeCount", 1));
  return out;
}

std::shared_ptr<SpeechConfig> MakeConfig(const std::string& subscription_key,
                                         const std::string& token,
                                         const std::string& region) {
  return !subscription_key.empty()
             ? SpeechConfig::FromSubscription(subscription_key, region)
             : SpeechConfig::FromAuthorizationToken(token, region);
}

PronunciationAssessmentGranularity ParseGranularity(const std::string& s) {
  if (s == "Word") return PronunciationAssessmentGranularity::Word;
  if (s == "FullText") return PronunciationAssessmentGranularity::FullText;
  return PronunciationAssessmentGranularity::Phoneme;
}

enum class WaitOutcome { kReady, kTimedOut, kShutdown };

template <typename Future>
WaitOutcome WaitForFuture(Future& future,
                          const std::atomic<bool>& shutdown,
                          std::chrono::steady_clock::time_point deadline) {
  while (!shutdown.load()) {
    const auto remaining = std::chrono::duration_cast<std::chrono::milliseconds>(
        deadline - std::chrono::steady_clock::now());
    if (remaining <= std::chrono::milliseconds::zero()) {
      return WaitOutcome::kTimedOut;
    }
    const auto slice = std::min(remaining, kPollSlice);
    if (future.wait_for(slice) == std::future_status::ready) {
      return WaitOutcome::kReady;
    }
  }
  return WaitOutcome::kShutdown;
}

template <typename Details>
std::string CancellationMessage(const std::shared_ptr<Details>& cancel) {
  std::ostringstream oss;
  oss << static_cast<int>(cancel->Reason) << ": " << cancel->ErrorDetails;
  return oss.str();
}

Outcome RunAssess(const ParsedArgs& args,
                  const std::atomic<bool>& shutdown,
                  std::chrono::steady_clock::time_point deadline) {
  if (args.audio_path.empty() || args.reference_text.empty() ||
      args.language.empty() || args.region.empty() ||
      (args.subscription_key.empty() && args.token.empty())) {
    return Failure("bad_args", "Missing required assessment arguments");
  }
  if (std::chrono::steady_clock::now() >= deadline) {
    return Failure("timeout", "Azure Speech assessment timed out while queued");
  }
  std::string phoneme_alphabet =
      args.phoneme_alphabet.empty() ? "IPA" : args.phoneme_alphabet;

  auto config = MakeConfig(args.subscription_key, args.token, args.region);
  config->SetSpeechRecognitionLanguage(args.language);

  auto audio_config = AudioConfig::FromWavFileInput(args.audio_path);
  auto pronunciation_config = PronunciationAssessmentConfig::Create(
      args.reference_text, PronunciationAssessmentGradingSystem::HundredMark,
      ParseGranularity(args.granularity), args.enable_miscue);
  if (args.enable_prosody) {
    pronunciation_config->EnableProsodyAssessment();
  }
  pronunciation_config->SetPhonemeAlphabet(phoneme_alphabet);
  pronunciation_config->SetNBestPhonemeCount(
      static_cast<uint32_t>(args.nbest_phoneme_count));

  auto recognizer = SpeechRecognizer::FromConfig(config, audio_config);
  pronunciation_config->ApplyTo(recognizer);
  auto future = recognizer->RecognizeOnceAsync();
  const auto wait = WaitForFuture(future, shutdown, deadline);
  if (wait == WaitOutcome::kShutdown) {
    return Failure("cancelled", "Azure Speech plugin shutting down");
  }
  if (wait == WaitOutcome::kTimedOut) {
    return Failure("timeout", "Azure Speech assessment timed out");
  }

  auto result = future.get();
  if (result->Reason == ResultReason::RecognizedSpeech) {
    std::string json = result->Properties.GetProperty(
        PropertyId::SpeechServiceResponse_JsonResult);
    if (json.empty()) return Failure("azure_speech_error", "Empty JsonResult");
    return SuccessText(std::move(json));
  }
  if (result->Reason == ResultReason::NoMatch) {
    return Failure("no_speech", "No speech detected");
  }
  return Failure("azure_speech_error",
                 CancellationMessage(CancellationDetails::FromResult(result)));
}

Outcome RunTranscribe(const ParsedArgs& args,
                      const std::atomic<bool>& shutdown,
                      std::chrono::steady_clock::time_point deadline) {
  if (args.audio_path.empty() || args.language.empty() ||
      args.subscription_key.empty() || args.region.empty()) {
    return Failure("bad_args", "Missing required transcription arguments");
  }
  if (std::chrono::steady_clock::now() >= deadline) {
    return Failure("timeout",
                   "Azure Speech transcription timed out while queued");
  }

  auto config =
      SpeechConfig::FromSubscription(args.subscription_key, args.region);
  config->SetSpeechRecognitionLanguage(args.language);

  auto audio_config = AudioConfig::FromWavFileInput(args.audio_path);
  auto recognizer = SpeechRecognizer::FromConfig(config, audio_config);
  auto future = recognizer->RecognizeOnceAsync();
  const auto wait = WaitForFuture(future, shutdown, deadline);
  if (wait == WaitOutcome::kShutdown) {
    return Failure("cancelled", "Azure Speech plugin shutting down");
  }
  if (wait == WaitOutcome::kTimedOut) {
    return Failure("timeout", "Azure Speech transcription timed out");
  }

  auto result = future.get();
  if (result->Reason == ResultReason::RecognizedSpeech) {
    return SuccessText(result->Text);
  }
  if (result->Reason == ResultReason::NoMatch) {
    return Failure("no_speech", "No speech detected");
  }
  return Failure("azure_speech_error",
                 CancellationMessage(CancellationDetails::FromResult(result)));
}

Outcome RunSynthesize(const ParsedArgs& args,
                      const std::atomic<bool>& shutdown,
                      std::chrono::steady_clock::time_point deadline) {
  if (args.text.empty() || args.language.empty() || args.region.empty() ||
      (args.subscription_key.empty() && args.token.empty())) {
    return Failure("bad_args", "Missing required synthesis arguments");
  }
  if (std::chrono::steady_clock::now() >= deadline) {
    return Failure("timeout", "Azure Speech synthesis timed out while queued");
  }

  auto config = MakeConfig(args.subscription_key, args.token, args.region);
  config->SetSpeechSynthesisLanguage(args.language);
  if (!args.voice.empty()) config->SetSpeechSynthesisVoiceName(args.voice);

  auto output_stream = AudioOutputStream::CreatePullStream();
  auto audio_config = AudioConfig::FromStreamOutput(output_stream);
  auto synthesizer = SpeechSynthesizer::FromConfig(config, audio_config);

  struct BoundaryState {
    std::mutex mutex;
    std::vector<WordBoundary> items;
  };
  auto boundary_state = std::make_shared<BoundaryState>();
  synthesizer->WordBoundary.Connect(
      [boundary_state](const SpeechSynthesisWordBoundaryEventArgs& e) {
        const auto duration_ms =
            std::chrono::duration_cast<std::chrono::milliseconds>(e.Duration);
        std::lock_guard<std::mutex> lock(boundary_state->mutex);
        boundary_state->items.push_back(
            {e.Text, static_cast<int64_t>(e.AudioOffset),
             duration_ms.count() * 10000});
      });

  auto future = synthesizer->SpeakTextAsync(args.text);
  const auto wait = WaitForFuture(future, shutdown, deadline);
  synthesizer->WordBoundary.DisconnectAll();
  if (wait == WaitOutcome::kShutdown) {
    return Failure("cancelled", "Azure Speech plugin shutting down");
  }
  if (wait == WaitOutcome::kTimedOut) {
    return Failure("timeout", "Azure Speech synthesis timed out");
  }

  auto result = future.get();
  if (result->Reason == ResultReason::SynthesizingAudioCompleted) {
    const auto audio = result->GetAudioData();
    if (!audio || audio->empty()) {
      return Failure("azure_speech_error", "Empty synthesis audio");
    }
    std::vector<WordBoundary> boundaries;
    {
      std::lock_guard<std::mutex> lock(boundary_state->mutex);
      boundaries = boundary_state->items;
    }
    return SuccessSynthesis(*audio, std::move(boundaries));
  }
  return Failure(
      "azure_speech_error",
      CancellationMessage(SpeechSynthesisCancellationDetails::FromResult(result)));
}

struct PendingCall {
  std::shared_ptr<PluginState> state;
  FlMethodCall* call;
  Outcome outcome;
};

FlValue* BuildSynthesisFlValue(const Outcome& outcome) {
  FlValue* map = fl_value_new_map();
  fl_value_set_string_take(
      map, "audio",
      fl_value_new_uint8_list(outcome.audio.data(), outcome.audio.size()));
  FlValue* boundaries = fl_value_new_list();
  for (const auto& wb : outcome.word_boundaries) {
    FlValue* entry = fl_value_new_map();
    fl_value_set_string_take(entry, "text",
                             fl_value_new_string(wb.text.c_str()));
    fl_value_set_string_take(entry, "audioOffset",
                             fl_value_new_int(wb.audio_offset));
    fl_value_set_string_take(entry, "duration",
                             fl_value_new_int(wb.duration_ticks));
    fl_value_append_take(boundaries, entry);
  }
  fl_value_set_string_take(map, "wordBoundaries", boundaries);
  return map;
}

gboolean RespondOnMainThread(gpointer data) {
  std::unique_ptr<PendingCall> pending(static_cast<PendingCall*>(data));
  if (pending->state->alive.load()) {
    g_autoptr(GError) error = nullptr;
    if (pending->outcome.ok) {
      g_autoptr(FlValue) value =
          pending->outcome.is_binary_synthesis
              ? BuildSynthesisFlValue(pending->outcome)
              : fl_value_new_string(pending->outcome.payload.c_str());
      fl_method_call_respond_success(pending->call, value, &error);
    } else {
      fl_method_call_respond_error(
          pending->call,
          pending->outcome.code.empty() ? "azure_speech_error"
                                        : pending->outcome.code.c_str(),
          pending->outcome.message.c_str(), nullptr, &error);
    }
    if (error != nullptr) {
      g_warning("azure_speech: failed to respond: %s", error->message);
    }
  }
  g_object_unref(pending->call);
  return G_SOURCE_REMOVE;
}

}  // namespace

struct _AzureSpeechPlugin {
  GObject parent_instance;
  std::shared_ptr<PluginState>* state;
};

G_DEFINE_TYPE(AzureSpeechPlugin, azure_speech_plugin, g_object_get_type())

static void HandleMethodCall(AzureSpeechPlugin* plugin,
                             FlMethodCall* method_call) {
  const std::string method = fl_method_call_get_name(method_call);
  FlValue* args = fl_method_call_get_args(method_call);

  if (method != "assess" && method != "transcribe" && method != "synthesize") {
    g_autoptr(FlMethodResponse) response =
        FL_METHOD_RESPONSE(fl_method_not_implemented_response_new());
    fl_method_call_respond(method_call, response, nullptr);
    return;
  }
  if (args == nullptr || fl_value_get_type(args) != FL_VALUE_TYPE_MAP) {
    fl_method_call_respond_error(method_call, "bad_args",
                                 "Expected map arguments", nullptr, nullptr);
    return;
  }

  auto state = *plugin->state;
  ParsedArgs parsed = ParseArgsOnMainThread(args);
  const auto deadline = std::chrono::steady_clock::now() + kOperationTimeout;
  g_object_ref(method_call);

  const bool accepted = state->Enqueue(
      method_call,
      [method, parsed = std::move(parsed), method_call, state, deadline]() {
        if (state->shutdown.load()) {
          g_idle_add(
              RespondOnMainThread,
              new PendingCall{state, method_call,
                              Failure("cancelled",
                                      "Azure Speech plugin shutting down")});
          return;
        }
        Outcome outcome;
        if (std::chrono::steady_clock::now() >= deadline) {
          outcome =
              Failure("timeout", "Azure Speech request timed out while queued");
        } else {
          try {
            if (method == "assess") {
              outcome = RunAssess(parsed, state->shutdown, deadline);
            } else if (method == "transcribe") {
              outcome = RunTranscribe(parsed, state->shutdown, deadline);
            } else {
              outcome = RunSynthesize(parsed, state->shutdown, deadline);
            }
          } catch (const std::exception& e) {
            outcome = Failure("azure_speech_error", e.what());
          } catch (...) {
            outcome = Failure("azure_speech_error", "Unknown native error");
          }
        }
        g_idle_add(RespondOnMainThread,
                   new PendingCall{state, method_call, std::move(outcome)});
      });
  if (!accepted) {
    fl_method_call_respond_error(
        method_call, state->shutdown.load() ? "cancelled" : "busy",
        state->shutdown.load() ? "Azure Speech plugin shutting down"
                               : "Azure Speech worker queue is full",
        nullptr, nullptr);
    g_object_unref(method_call);
  }
}

static void MethodCallCb(FlMethodChannel* channel, FlMethodCall* method_call,
                         gpointer user_data) {
  HandleMethodCall(AZURE_SPEECH_PLUGIN(user_data), method_call);
}

static void azure_speech_plugin_dispose(GObject* object) {
  AzureSpeechPlugin* self = AZURE_SPEECH_PLUGIN(object);
  if (self->state != nullptr && *self->state != nullptr) {
    (*self->state)->Shutdown();
  }
  G_OBJECT_CLASS(azure_speech_plugin_parent_class)->dispose(object);
}

static void azure_speech_plugin_finalize(GObject* object) {
  AzureSpeechPlugin* self = AZURE_SPEECH_PLUGIN(object);
  delete self->state;
  self->state = nullptr;
  G_OBJECT_CLASS(azure_speech_plugin_parent_class)->finalize(object);
}

static void azure_speech_plugin_class_init(AzureSpeechPluginClass* klass) {
  G_OBJECT_CLASS(klass)->dispose = azure_speech_plugin_dispose;
  G_OBJECT_CLASS(klass)->finalize = azure_speech_plugin_finalize;
}

static void azure_speech_plugin_init(AzureSpeechPlugin* self) {
  self->state = new std::shared_ptr<PluginState>(std::make_shared<PluginState>());
}

void azure_speech_plugin_register_with_registrar(FlPluginRegistrar* registrar) {
  AzureSpeechPlugin* plugin = AZURE_SPEECH_PLUGIN(
      g_object_new(azure_speech_plugin_get_type(), nullptr));

  g_autoptr(FlStandardMethodCodec) codec = fl_standard_method_codec_new();
  g_autoptr(FlMethodChannel) channel = fl_method_channel_new(
      fl_plugin_registrar_get_messenger(registrar), "azure_speech",
      FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(
      channel, MethodCallCb, g_object_ref(plugin), g_object_unref);

  g_object_unref(plugin);
}
