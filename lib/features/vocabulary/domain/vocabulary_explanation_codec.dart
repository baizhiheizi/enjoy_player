/// Encode/decode vocabulary explanation JSON blobs.
library;

import 'dart:convert';

import 'package:enjoy_player/core/cache/lru_store.dart';
import 'package:enjoy_player/features/ai/domain/models/contextual_translation_result.dart';
import 'package:enjoy_player/features/ai/domain/models/dictionary_result.dart';
import 'package:meta/meta.dart';

final L1Store<String, DictionaryResult> _dictionaryDecodes = L1Store(
  capacity: 8,
);

final L1Store<String, ContextualTranslationResult> _contextualDecodes = L1Store(
  capacity: 8,
);

@visibleForTesting
int dictionaryDecodeDerivationCount = 0;

@visibleForTesting
int contextualDecodeDerivationCount = 0;

String encodeDictionaryExplanation(DictionaryResult result) =>
    jsonEncode(result.toJson());

DictionaryResult? decodeDictionaryExplanation(String? raw) =>
    _decodeCached(raw, _dictionaryDecodes, () {
      dictionaryDecodeDerivationCount++;
    }, DictionaryResult.fromJson);

String encodeContextualExplanation(ContextualTranslationResult result) =>
    jsonEncode(result.toJson());

ContextualTranslationResult? decodeContextualExplanation(String? raw) =>
    _decodeCached(raw, _contextualDecodes, () {
      contextualDecodeDerivationCount++;
    }, ContextualTranslationResult.fromJson);

T? _decodeCached<T>(
  String? raw,
  L1Store<String, T> cache,
  void Function() onDerive,
  T Function(Map<String, dynamic> json) fromJson,
) {
  if (raw == null || raw.isEmpty) return null;
  final cached = cache.peek(raw);
  if (cached != null) return cached;
  onDerive();
  try {
    final json = jsonDecode(raw);
    if (json is! Map<String, dynamic> || json.isEmpty) return null;
    final result = fromJson(json);
    cache.put(raw, result);
    return result;
  } catch (_) {
    return null;
  }
}
