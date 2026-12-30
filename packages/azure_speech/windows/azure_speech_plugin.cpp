#include "azure_speech_plugin.h"

#include <flutter/method_channel.h>
#include <flutter/plugin_registrar_windows.h>
#include <flutter/standard_method_codec.h>

#include <algorithm>
#include <atomic>
#include <chrono>
#include <condition_variable>
#include <cstdint>
#include <deque>
#include <functional>
#include <future>
#include <memory>
#include <mutex>
#include <sstream>
#include <string>
#include <thread>
#include <vector>

#include <speechapi_cxx.h>

using Microsoft::CognitiveServices::Speech::Audio::AudioConfig;
using Microsoft::CognitiveServices::Speech::Audio::AudioOutputStream;
using Microsoft::CognitiveServices::Speech::CancellationDetails;
using Microsoft::CognitiveServices::Speech::PropertyId;
using Microsoft::CognitiveServices::Speech::PronunciationAssessmentConfig;
using Microsoft::CognitiveServices::Speech::PronunciationAssessmentGranularity;
using Microsoft::CognitiveServices::Speech::PronunciationAssessmentGradingSystem;
using Microsoft::CognitiveServices::Speech::ResultReason;
using Microsoft::CognitiveServices::Speech::SpeechConfig;
using Microsoft::CognitiveServices::Speech::SpeechRecognizer;
using Microsoft::CognitiveServices::Speech::SpeechSynthesizer;
using Microsoft::CognitiveServices::Speech::SpeechSynthesisCancellationDetails;

namespace azure_speech {

namespace {

constexpr size_t kMaxWorkers = 4;
constexpr size_t kMaxPendingTasks = 16;
constexpr auto kOperationTimeout = std::chrono::seconds(55);
constexpr auto kPollSlice = std::chrono::milliseconds(100);

struct Outcome {
  bool ok = false;
  flutter::EncodableValue value;
  std::string code;
  std::string message;
};

Outcome Success(flutter::EncodableValue value) {
  Outcome out;
  out.ok = true;
  out.value = std::move(value);
  return out;
}

Outcome Failure(std::string code, std::string message) {
  Outcome out;
  out.code = std::move(code);
  out.message = std::move(message);
  return out;
}

std::string GetString(const flutter::EncodableMap& map, const char* key) {
  auto it = map.find(flutter::EncodableValue(key));
  if (it == map.end()) return {};
  const auto* s = std::get_if<std::string>(&it->second);
  return s ? *s : std::string();
}

bool GetBool(const flutter::EncodableMap& map, const char* key, bool def) {
  auto it = map.find(flutter::EncodableValue(key));
  if (it == map.end()) return def;
  const auto* b = std::get_if<bool>(&it->second);
  return b ? *b : def;
}

int GetInt(const flutter::EncodableMap& map, const char* key, int def) {
  auto it = map.find(flutter::EncodableValue(key));
  if (it == map.end()) return def;
  if (const auto* i = std::get_if<int32_t>(&it->second)) return *i;
  if (const auto* i64 = std::get_if<int64_t>(&it->second)) return static_cast<int>(*i64);
  return def;
}

PronunciationAssessmentGranularity ParseGranularity(const std::string& s) {
  if (s == "Word") return PronunciationAssessmentGranularity::Word;
  if (s == "FullText") return PronunciationAssessmentGranularity::FullText;
  return PronunciationAssessmentGranularity::Phoneme;
}

enum class WaitOutcome { kReady, kTimedOut, kShutdown };

// Poll in short slices so plugin teardown never stalls for the full timeout.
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
    const auto slice = (std::min)(remaining, kPollSlice);
    if (future.wait_for(slice) == std::future_status::ready) {
      return WaitOutcome::kReady;
    }
  }
  return WaitOutcome::kShutdown;
}

Outcome RunSynthesize(const flutter::EncodableMap& args,
                      const std::atomic<bool>& shutdown,
                      std::chrono::steady_clock::time_point deadline) {
  const std::string text = GetString(args, "text");
  const std::string language = GetString(args, "language");
  const std::string token = GetString(args, "token");
  const std::string subscription_key = GetString(args, "subscriptionKey");
  const std::string region = GetString(args, "region");
  const std::string voice = GetString(args, "voice");
  if (text.empty() || language.empty() || region.empty() ||
      (subscription_key.empty() && token.empty())) {
    return Failure("bad_args", "Missing required synthesis arguments");
  }
  if (std::chrono::steady_clock::now() >= deadline) {
    return Failure("timeout", "Azure Speech synthesis timed out while queued");
  }

  std::shared_ptr<SpeechConfig> config;
  if (!subscription_key.empty()) {
    config = SpeechConfig::FromSubscription(subscription_key, region);
  } else {
    config = SpeechConfig::FromAuthorizationToken(token, region);
  }
  config->SetSpeechSynthesisLanguage(language);
  if (!voice.empty()) {
    config->SetSpeechSynthesisVoiceName(voice);
  }

  // Disable auto-playback by routing synthesis to a memory-backed audio
  // output stream instead of the default speakers.
  auto audio_output_stream = AudioOutputStream::CreatePullStream();
  auto audio_config = AudioConfig::FromStreamOutput(audio_output_stream);
  auto synthesizer = SpeechSynthesizer::FromConfig(config, audio_config);

  struct WordBoundaryInfo {
    std::string text;
    int64_t audioOffset;
    int64_t duration;
  };
  struct BoundaryState {
    std::mutex mutex;
    std::vector<WordBoundaryInfo> items;
  };
  // Shared ownership keeps the boundary vector valid if a late SDK event fires
  // after timeout or shutdown returns from RunSynthesize.
  auto boundary_state = std::make_shared<BoundaryState>();

  synthesizer->WordBoundary.Connect(
      [boundary_state](const Microsoft::CognitiveServices::Speech::
                           SpeechSynthesisWordBoundaryEventArgs& args) {
        const auto duration_ms =
            std::chrono::duration_cast<std::chrono::milliseconds>(
                args.Duration);
        std::lock_guard<std::mutex> lock(boundary_state->mutex);
        boundary_state->items.push_back(
            {args.Text,
             static_cast<int64_t>(args.AudioOffset),
             duration_ms.count() * 10000});
      });

  auto future = synthesizer->SpeakTextAsync(text);
  const auto wait = WaitForFuture(future, shutdown, deadline);
  synthesizer->WordBoundary.DisconnectAll();
  if (wait == WaitOutcome::kShutdown) {
    return Failure("cancelled", "Azure Speech plugin shutting down");
  }
  if (wait == WaitOutcome::kTimedOut) {
    return Failure("timeout", "Azure Speech synthesis timed out");
  }

  auto speech_result = future.get();
  if (speech_result->Reason == ResultReason::SynthesizingAudioCompleted) {
    const auto audio = speech_result->GetAudioData();
    if (!audio || audio->empty()) {
      return Failure("azure_speech_error", "Empty synthesis audio");
    }
    flutter::EncodableList boundaries_list;
    {
      std::lock_guard<std::mutex> lock(boundary_state->mutex);
      boundaries_list.reserve(boundary_state->items.size());
      for (const auto& wb : boundary_state->items) {
        boundaries_list.push_back(flutter::EncodableValue(flutter::EncodableMap{
            {flutter::EncodableValue("text"), flutter::EncodableValue(wb.text)},
            {flutter::EncodableValue("audioOffset"),
             flutter::EncodableValue(wb.audioOffset)},
            {flutter::EncodableValue("duration"),
             flutter::EncodableValue(wb.duration)},
        }));
      }
    }
    return Success(flutter::EncodableValue(flutter::EncodableMap{
        {flutter::EncodableValue("audio"),
         flutter::EncodableValue(std::vector<uint8_t>(*audio))},
        {flutter::EncodableValue("wordBoundaries"),
         flutter::EncodableValue(std::move(boundaries_list))},
    }));
  }

  auto cancel = SpeechSynthesisCancellationDetails::FromResult(speech_result);
  std::ostringstream oss;
  oss << static_cast<int>(cancel->Reason) << ": " << cancel->ErrorDetails;
  return Failure("azure_speech_error", oss.str());
}

Outcome RunAssess(const flutter::EncodableMap& args,
                  const std::atomic<bool>& shutdown,
                  std::chrono::steady_clock::time_point deadline) {
  const std::string audio_path = GetString(args, "audioPath");
  const std::string reference_text = GetString(args, "referenceText");
  const std::string language = GetString(args, "language");
  const std::string token = GetString(args, "token");
  const std::string subscription_key = GetString(args, "subscriptionKey");
  const std::string region = GetString(args, "region");
  if (audio_path.empty() || reference_text.empty() || language.empty() ||
      region.empty() || (subscription_key.empty() && token.empty())) {
    return Failure("bad_args", "Missing required assessment arguments");
  }
  if (std::chrono::steady_clock::now() >= deadline) {
    return Failure("timeout", "Azure Speech assessment timed out while queued");
  }

  const bool enable_prosody = GetBool(args, "enableProsody", true);
  const bool enable_miscue = GetBool(args, "enableMiscue", true);
  const int nbest = (std::max)(0, GetInt(args, "nbestPhonemeCount", 1));
  std::string phoneme_alphabet = GetString(args, "phonemeAlphabet");
  if (phoneme_alphabet.empty()) phoneme_alphabet = "IPA";
  std::string gran_s = GetString(args, "granularity");
  if (gran_s.empty()) gran_s = "Phoneme";

  auto config = !subscription_key.empty()
                    ? SpeechConfig::FromSubscription(subscription_key, region)
                    : SpeechConfig::FromAuthorizationToken(token, region);
  config->SetSpeechRecognitionLanguage(language);

  auto audio_config = AudioConfig::FromWavFileInput(audio_path);
  auto pronunciation_config = PronunciationAssessmentConfig::Create(
      reference_text, PronunciationAssessmentGradingSystem::HundredMark,
      ParseGranularity(gran_s), enable_miscue);
  if (enable_prosody) {
    pronunciation_config->EnableProsodyAssessment();
  }
  pronunciation_config->SetPhonemeAlphabet(phoneme_alphabet);
  pronunciation_config->SetNBestPhonemeCount(static_cast<uint32_t>(nbest));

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

  auto speech_result = future.get();
  if (speech_result->Reason == ResultReason::RecognizedSpeech) {
    std::string json = speech_result->Properties.GetProperty(
        PropertyId::SpeechServiceResponse_JsonResult);
    if (json.empty()) {
      return Failure("azure_speech_error", "Empty JsonResult");
    }
    return Success(flutter::EncodableValue(std::move(json)));
  }
  if (speech_result->Reason == ResultReason::NoMatch) {
    return Failure("no_speech", "No speech detected");
  }

  auto cancel = CancellationDetails::FromResult(speech_result);
  std::ostringstream oss;
  oss << static_cast<int>(cancel->Reason) << ": " << cancel->ErrorDetails;
  return Failure("azure_speech_error", oss.str());
}

Outcome RunTranscribe(const flutter::EncodableMap& args,
                      const std::atomic<bool>& shutdown,
                      std::chrono::steady_clock::time_point deadline) {
  const std::string audio_path = GetString(args, "audioPath");
  const std::string language = GetString(args, "language");
  const std::string subscription_key = GetString(args, "subscriptionKey");
  const std::string region = GetString(args, "region");
  if (audio_path.empty() || language.empty() || subscription_key.empty() ||
      region.empty()) {
    return Failure("bad_args", "Missing required transcription arguments");
  }
  if (std::chrono::steady_clock::now() >= deadline) {
    return Failure("timeout",
                   "Azure Speech transcription timed out while queued");
  }

  auto config = SpeechConfig::FromSubscription(subscription_key, region);
  config->SetSpeechRecognitionLanguage(language);

  auto audio_config = AudioConfig::FromWavFileInput(audio_path);
  auto recognizer = SpeechRecognizer::FromConfig(config, audio_config);

  auto future = recognizer->RecognizeOnceAsync();
  const auto wait = WaitForFuture(future, shutdown, deadline);
  if (wait == WaitOutcome::kShutdown) {
    return Failure("cancelled", "Azure Speech plugin shutting down");
  }
  if (wait == WaitOutcome::kTimedOut) {
    return Failure("timeout", "Azure Speech transcription timed out");
  }

  auto speech_result = future.get();
  if (speech_result->Reason == ResultReason::RecognizedSpeech) {
    return Success(flutter::EncodableValue(speech_result->Text));
  }
  if (speech_result->Reason == ResultReason::NoMatch) {
    return Failure("no_speech", "No speech detected");
  }

  auto cancel = CancellationDetails::FromResult(speech_result);
  std::ostringstream oss;
  oss << static_cast<int>(cancel->Reason) << ": " << cancel->ErrorDetails;
  return Failure("azure_speech_error", oss.str());
}

void DispatchResult(
    const std::shared_ptr<flutter::MethodResult<flutter::EncodableValue>>&
        result,
    Outcome outcome) {
  if (outcome.ok) {
    result->Success(std::move(outcome.value));
    return;
  }
  result->Error(outcome.code.empty() ? "azure_speech_error" : outcome.code,
                outcome.message, flutter::EncodableValue());
}

}  // namespace

struct AzureSpeechPlugin::WorkerPool {
  std::mutex mutex;
  std::condition_variable cv;
  std::deque<std::function<void()>> queue;
  size_t active_workers = 0;
  std::vector<std::thread> workers;
  std::atomic<bool> shutdown{false};

  ~WorkerPool() { Shutdown(); }

  bool Enqueue(std::function<void()> task) {
    std::lock_guard<std::mutex> lock(mutex);
    if (shutdown.load() || queue.size() >= kMaxPendingTasks) {
      return false;
    }
    queue.push_back(std::move(task));
    if (workers.size() < kMaxWorkers &&
        (active_workers + queue.size()) > workers.size()) {
      workers.emplace_back([this]() { WorkerLoop(); });
    }
    cv.notify_one();
    return true;
  }

  void Shutdown() {
    std::vector<std::thread> to_join;
    {
      std::lock_guard<std::mutex> lock(mutex);
      if (shutdown.exchange(true)) return;
      queue.clear();
      to_join = std::move(workers);
    }
    cv.notify_all();
    for (auto& worker : to_join) {
      if (worker.joinable()) worker.join();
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
        task = std::move(queue.front());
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

void AzureSpeechPlugin::RegisterWithRegistrar(
    flutter::PluginRegistrarWindows* registrar) {
  auto plugin = std::make_unique<AzureSpeechPlugin>();
  plugin->channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          registrar->messenger(), "azure_speech",
          &flutter::StandardMethodCodec::GetInstance());

  plugin->channel_->SetMethodCallHandler(
      [ptr = plugin.get()](const auto& call, auto result) {
        ptr->HandleMethodCall(call, std::move(result));
      });

  registrar->AddPlugin(std::move(plugin));
}

AzureSpeechPlugin::AzureSpeechPlugin()
    : worker_pool_(std::make_shared<WorkerPool>()) {}

AzureSpeechPlugin::~AzureSpeechPlugin() {
  if (channel_) {
    channel_->SetMethodCallHandler(nullptr);
  }
  // Join all worker threads before channel_ is destroyed so no worker can use
  // a dangling MethodResult/messenger during engine teardown.
  if (worker_pool_) {
    worker_pool_->Shutdown();
  }
}

void AzureSpeechPlugin::HandleMethodCall(
    const flutter::MethodCall<flutter::EncodableValue>& method_call,
    std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
  const auto* args = std::get_if<flutter::EncodableMap>(method_call.arguments());
  if (!args) {
    result->Error("bad_args", "Expected map arguments");
    return;
  }

  const std::string method = method_call.method_name();
  if (method != "assess" && method != "transcribe" && method != "synthesize") {
    result->NotImplemented();
    return;
  }

  auto shared_result =
      std::shared_ptr<flutter::MethodResult<flutter::EncodableValue>>(
          std::move(result));
  auto args_copy = *args;
  auto pool = worker_pool_;
  const auto deadline = std::chrono::steady_clock::now() + kOperationTimeout;

  const bool accepted =
      pool->Enqueue([method, args_copy, shared_result, pool, deadline]() {
        if (pool->shutdown.load()) return;
        Outcome outcome;
        if (std::chrono::steady_clock::now() >= deadline) {
          outcome =
              Failure("timeout", "Azure Speech request timed out while queued");
        } else {
          try {
            if (method == "assess") {
              outcome = RunAssess(args_copy, pool->shutdown, deadline);
            } else if (method == "transcribe") {
              outcome = RunTranscribe(args_copy, pool->shutdown, deadline);
            } else {
              outcome = RunSynthesize(args_copy, pool->shutdown, deadline);
            }
          } catch (const std::exception& e) {
            outcome = Failure("azure_speech_error", e.what());
          } catch (...) {
            outcome = Failure("azure_speech_error", "Unknown native error");
          }
        }
        if (!pool->shutdown.load()) {
          DispatchResult(shared_result, std::move(outcome));
        }
      });
  if (!accepted) {
    shared_result->Error(pool->shutdown.load() ? "cancelled" : "busy",
                         pool->shutdown.load()
                             ? "Azure Speech plugin shutting down"
                             : "Azure Speech worker queue is full");
  }
}

}  // namespace azure_speech
