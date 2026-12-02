/// Provider-aware voice catalog for Craft TTS (Azure Neural vs OpenAI-compatible).
library;

import 'package:flutter/foundation.dart';

import 'package:enjoy_player/features/ai/domain/ai_provider.dart';
import 'package:enjoy_player/features/ai/domain/ai_service_config.dart';
import 'package:enjoy_player/features/ai/domain/openai_tts_voices.dart';
import 'package:enjoy_player/features/ai/domain/speech_byok_kind.dart';

import 'azure_voice.dart' as azure;

/// Reserved key in `CraftPreferences.voices` for the remembered OpenAI voice.
const String kOpenAiVoicePreferenceKey = 'openai';

/// Which voice family the active TTS provider expects.
enum TtsVoiceBackend { azure, openAi }

/// One voice option surfaced in the Craft voice picker.
@immutable
final class TtsVoiceOption {
  const TtsVoiceOption({required this.id, required this.label});

  final String id;
  final String label;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TtsVoiceOption && other.id == id && other.label == label;

  @override
  int get hashCode => Object.hash(id, label);
}

/// Active TTS voice catalog resolved from the user's TTS provider settings.
@immutable
final class TtsVoiceCatalog {
  const TtsVoiceCatalog.azure()
    : backend = TtsVoiceBackend.azure,
      includeExtendedOpenAiVoices = false;

  const TtsVoiceCatalog.openAi({this.includeExtendedOpenAiVoices = false})
    : backend = TtsVoiceBackend.openAi;

  factory TtsVoiceCatalog.fromTtsConfig(AIServiceConfig ttsConfig) {
    if (ttsConfig.provider == AIProvider.byok &&
        ttsConfig.speechByok?.kind == SpeechByokKind.openAiCompatible) {
      return TtsVoiceCatalog.openAi(
        includeExtendedOpenAiVoices: isOpenAiGpt4oMiniTtsModel(
          ttsConfig.speechByok?.model,
        ),
      );
    }
    return const TtsVoiceCatalog.azure();
  }

  final TtsVoiceBackend backend;

  /// True when the configured OpenAI TTS model supports the extended
  /// `gpt-4o-mini-tts` voices (`ballad`, `cedar`, `marin`, `verse`).
  final bool includeExtendedOpenAiVoices;

  bool get isOpenAi => backend == TtsVoiceBackend.openAi;

  /// Key used to persist a remembered voice in `CraftPreferences.voices`.
  String preferenceKey(String baseLang) =>
      isOpenAi ? kOpenAiVoicePreferenceKey : baseLang.toLowerCase();

  /// Voices selectable for [baseLang] under this backend.
  List<TtsVoiceOption> voicesForLanguage(String baseLang) {
    switch (backend) {
      case TtsVoiceBackend.azure:
        return [
          for (final v in azure.voicesForLanguage(baseLang))
            TtsVoiceOption(id: v.id, label: v.label),
        ];
      case TtsVoiceBackend.openAi:
        final openAiVoices = includeExtendedOpenAiVoices
            ? kOpenAiTtsVoices
            : kOpenAiStandardTtsVoices;
        return [
          for (final v in openAiVoices)
            TtsVoiceOption(id: v.id, label: v.label),
        ];
    }
  }

  /// Default voice for [baseLang] under this backend, or `null` when unsupported.
  TtsVoiceOption? defaultVoiceForLanguage(String baseLang) {
    switch (backend) {
      case TtsVoiceBackend.azure:
        final v = azure.defaultVoiceForLanguage(baseLang);
        return v == null ? null : TtsVoiceOption(id: v.id, label: v.label);
      case TtsVoiceBackend.openAi:
        final first = kOpenAiStandardTtsVoices.first;
        return TtsVoiceOption(id: first.id, label: first.label);
    }
  }

  bool containsVoiceForLanguage(String baseLang, String? voiceId) {
    if (voiceId == null || voiceId.isEmpty) return false;
    return voicesForLanguage(baseLang).any((v) => v.id == voiceId);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TtsVoiceCatalog &&
          other.backend == backend &&
          other.includeExtendedOpenAiVoices == includeExtendedOpenAiVoices;

  @override
  int get hashCode => Object.hash(backend, includeExtendedOpenAiVoices);
}

/// Maps an Azure or OpenAI voice id to its display label, falling back to the
/// raw id for custom OpenAI-compatible voices.
String? ttsVoiceDisplayLabel(String? voiceId) {
  if (voiceId == null || voiceId.isEmpty) return null;
  for (final v in azure.kAzureVoices) {
    if (v.id == voiceId) return v.label;
  }
  return openAiTtsVoiceLabel(voiceId) ?? voiceId;
}
