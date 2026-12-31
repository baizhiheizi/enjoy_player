import 'dart:async';

import 'package:enjoy_player/features/ai/domain/capabilities/asr_capability.dart';
import 'package:enjoy_player/features/ai/domain/capabilities/assessment_capability.dart';
import 'package:enjoy_player/features/ai/domain/capabilities/dictionary_capability.dart';
import 'package:enjoy_player/features/ai/domain/capabilities/llm_capability.dart';
import 'package:enjoy_player/features/ai/domain/chat_message.dart';
import 'package:enjoy_player/features/ai/domain/models/asr_request.dart';
import 'package:enjoy_player/features/ai/domain/models/asr_result.dart';
import 'package:enjoy_player/features/ai/domain/models/assessment_request.dart';
import 'package:enjoy_player/features/ai/domain/models/assessment_result.dart';
import 'package:enjoy_player/features/ai/domain/models/dictionary_result.dart';

/// Recording [AsrCapability] double with optional error injection.
class FakeAsrCapability implements AsrCapability {
  FakeAsrCapability({this.throwOnTranscribe = false, this.error});

  int calls = 0;
  bool throwOnTranscribe;
  Object? error;
  AsrRequest? lastRequest;

  @override
  Future<AsrResult> transcribe(AsrRequest request) async {
    calls++;
    lastRequest = request;
    final configuredError = error;
    if (configuredError != null) throw configuredError;
    if (throwOnTranscribe) throw StateError('asr boom');
    return const AsrResult(text: 'fake asr transcription');
  }
}

/// Recording [LlmCapability] double supporting gating, echoing, and errors.
class FakeLlmCapability implements LlmCapability {
  FakeLlmCapability({
    this.throwOnComplete = false,
    this.error,
    this.echoPrompt = false,
    this.unimplementedText = false,
  });

  int calls = 0;
  bool throwOnComplete;
  Object? error;
  final bool echoPrompt;
  final bool unimplementedText;
  Completer<String>? gate;

  @override
  Future<String> generateChatCompletion({
    required List<ChatMessage> messages,
    double? temperature,
    int? maxTokens,
    Map<String, dynamic>? responseFormat,
  }) async {
    calls++;
    final pending = gate;
    if (pending != null) await pending.future;
    final configuredError = error;
    if (configuredError != null) throw configuredError;
    if (throwOnComplete) throw StateError('chat boom');
    if (echoPrompt) return 'echo:${messages.last.content}';
    return 'fake chat reply';
  }

  @override
  Future<String> generateText({
    String? systemPrompt,
    required String userPrompt,
    double? temperature,
    int? maxTokens,
  }) async {
    if (unimplementedText) throw UnimplementedError();
    if (echoPrompt) return 'echo:$userPrompt';
    return 'fake text';
  }
}

/// Recording [DictionaryCapability] double supporting single results or queued
/// outcomes (values or thrown [Exception]s).
class FakeDictionaryCapability implements DictionaryCapability {
  FakeDictionaryCapability({
    this.throwOnLookup = false,
    this.error,
    this.result = defaultResult,
    this._outcomes,
  });

  static const defaultResult = DictionaryResult(
    word: 'fake',
    sourceLanguage: 'en',
    targetLanguage: 'zh',
    senses: <DictionarySense>[],
  );

  int calls = 0;
  bool throwOnLookup;
  Object? error;
  String? lastWord;
  DictionaryResult result;
  final List<Object>? _outcomes;

  @override
  Future<DictionaryResult> lookupDictionary({
    required String word,
    required String sourceLanguage,
    required String targetLanguage,
    bool? forceRefresh,
  }) async {
    final outcomes = _outcomes;
    final index = calls;
    calls++;
    lastWord = word;
    if (outcomes != null && outcomes.isNotEmpty) {
      final outcome =
          outcomes[index < outcomes.length ? index : outcomes.length - 1];
      if (outcome is Exception) throw outcome;
      return outcome as DictionaryResult;
    }
    final configuredError = error;
    if (configuredError != null) throw configuredError;
    if (throwOnLookup) throw StateError('dictionary boom');
    return result;
  }
}

/// Recording [AssessmentCapability] double with optional result, gate, or error.
class FakeAssessmentCapability implements AssessmentCapability {
  FakeAssessmentCapability({this.result, this.error, this.gate});

  int calls = 0;
  Object? error;
  Completer<AssessmentResult>? gate;
  final Completer<void> assessStarted = Completer<void>();
  AssessmentRequest? lastRequest;
  String? lastLanguage;
  AssessmentResult? result;

  @override
  Future<AssessmentResult> assess(AssessmentRequest request) async {
    calls++;
    lastRequest = request;
    lastLanguage = request.language;
    if (!assessStarted.isCompleted) assessStarted.complete();
    final pending = gate;
    if (pending != null) return pending.future;
    final configuredError = error;
    if (configuredError != null) throw configuredError;
    final r = result;
    if (r == null) {
      throw UnimplementedError('no result configured');
    }
    return r;
  }
}
