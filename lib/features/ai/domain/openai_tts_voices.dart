/// OpenAI `/audio/speech` voice catalog and cross-backend voice guards.
library;

import 'package:flutter/foundation.dart';

/// One built-in OpenAI TTS voice.
@immutable
final class OpenAiTtsVoice {
  const OpenAiTtsVoice({
    required this.id,
    required this.label,
    this.requiresGpt4oMiniTts = false,
  });

  final String id;
  final String label;

  /// True for voices supported by `gpt-4o-mini-tts` but rejected by `tts-1` /
  /// `tts-1-hd`.
  final bool requiresGpt4oMiniTts;
}

const String kDefaultOpenAiTtsVoice = 'alloy';

/// Full catalog of built-in OpenAI `/audio/speech` voices.
const List<OpenAiTtsVoice> kOpenAiTtsVoices = [
  OpenAiTtsVoice(id: 'alloy', label: 'Alloy'),
  OpenAiTtsVoice(id: 'ash', label: 'Ash'),
  OpenAiTtsVoice(id: 'ballad', label: 'Ballad', requiresGpt4oMiniTts: true),
  OpenAiTtsVoice(id: 'cedar', label: 'Cedar', requiresGpt4oMiniTts: true),
  OpenAiTtsVoice(id: 'coral', label: 'Coral'),
  OpenAiTtsVoice(id: 'echo', label: 'Echo'),
  OpenAiTtsVoice(id: 'fable', label: 'Fable'),
  OpenAiTtsVoice(id: 'marin', label: 'Marin', requiresGpt4oMiniTts: true),
  OpenAiTtsVoice(id: 'nova', label: 'Nova'),
  OpenAiTtsVoice(id: 'onyx', label: 'Onyx'),
  OpenAiTtsVoice(id: 'sage', label: 'Sage'),
  OpenAiTtsVoice(id: 'shimmer', label: 'Shimmer'),
  OpenAiTtsVoice(id: 'verse', label: 'Verse', requiresGpt4oMiniTts: true),
];

/// Subset supported across `tts-1`, `tts-1-hd`, and `gpt-4o-mini-tts`.
final List<OpenAiTtsVoice> kOpenAiStandardTtsVoices =
    List<OpenAiTtsVoice>.unmodifiable(
      kOpenAiTtsVoices.where((v) => !v.requiresGpt4oMiniTts),
    );

final Set<String> _kOpenAiVoiceIds = Set<String>.unmodifiable(
  kOpenAiTtsVoices.map((v) => v.id),
);

final Set<String> _kGpt4oMiniOnlyVoiceIds = Set<String>.unmodifiable(
  kOpenAiTtsVoices.where((v) => v.requiresGpt4oMiniTts).map((v) => v.id),
);

final RegExp _kAzureNeuralVoicePattern = RegExp(
  r'^[a-z]{2,3}(?:-[A-Za-z0-9]{2,8})+-[A-Za-z0-9:_-]+Neural$',
);

String _normalizeOpenAiModelId(String? model) {
  final trimmed = model?.trim().toLowerCase() ?? '';
  final slash = trimmed.lastIndexOf('/');
  return slash >= 0 ? trimmed.substring(slash + 1) : trimmed;
}

bool isOpenAiGpt4oMiniTtsModel(String? model) {
  final normalized = _normalizeOpenAiModelId(model);
  return normalized == 'gpt-4o-mini-tts' ||
      normalized.startsWith('gpt-4o-mini-tts-');
}

bool isOpenAiLegacyTts1Model(String? model) {
  final normalized = _normalizeOpenAiModelId(model);
  return normalized == 'tts-1' ||
      normalized == 'tts-1-hd' ||
      normalized.startsWith('tts-1-');
}

/// Returns built-in OpenAI voices accepted by [model].
List<OpenAiTtsVoice> openAiTtsVoicesForModel(String? model) {
  return isOpenAiGpt4oMiniTtsModel(model)
      ? kOpenAiTtsVoices
      : kOpenAiStandardTtsVoices;
}

bool isKnownOpenAiTtsVoice(String voiceId) =>
    _kOpenAiVoiceIds.contains(voiceId.trim().toLowerCase());

String? openAiTtsVoiceLabel(String? voiceId) {
  final trimmed = voiceId?.trim();
  if (trimmed == null || trimmed.isEmpty) return null;
  final lower = trimmed.toLowerCase();
  for (final v in kOpenAiTtsVoices) {
    if (v.id == lower) return v.label;
  }
  return null;
}

bool looksLikeAzureNeuralVoiceId(String voiceId) =>
    _kAzureNeuralVoicePattern.hasMatch(voiceId.trim());

/// Resolves the voice id sent to an OpenAI-compatible `/audio/speech` endpoint.
///
/// Falls back to [kDefaultOpenAiTtsVoice] when blank, Azure-formatted, or a
/// `gpt-4o-mini-tts`-only voice paired with a `tts-1*` model. Unknown custom
/// voice ids pass through unchanged for third-party OpenAI-compatible servers.
String resolveOpenAiTtsVoice(String? requestedVoice, {String? model}) {
  final trimmed = requestedVoice?.trim();
  if (trimmed == null ||
      trimmed.isEmpty ||
      looksLikeAzureNeuralVoiceId(trimmed)) {
    return kDefaultOpenAiTtsVoice;
  }
  final lower = trimmed.toLowerCase();
  if (isOpenAiLegacyTts1Model(model) &&
      _kGpt4oMiniOnlyVoiceIds.contains(lower)) {
    return kDefaultOpenAiTtsVoice;
  }
  if (_kOpenAiVoiceIds.contains(lower)) {
    return lower;
  }
  return trimmed;
}

/// Resolves the voice id sent to Azure Speech synthesis.
///
/// Drops known OpenAI built-in voice ids so switching back from OpenAI BYOK
/// never passes e.g. `'alloy'` to the Azure Speech SDK.
String? resolveAzureTtsVoice(String? requestedVoice, {String? fallbackVoice}) {
  final trimmed = requestedVoice?.trim();
  if (trimmed != null &&
      trimmed.isNotEmpty &&
      !isKnownOpenAiTtsVoice(trimmed)) {
    return trimmed;
  }
  final fallback = fallbackVoice?.trim();
  if (fallback != null &&
      fallback.isNotEmpty &&
      !isKnownOpenAiTtsVoice(fallback)) {
    return fallback;
  }
  return null;
}
