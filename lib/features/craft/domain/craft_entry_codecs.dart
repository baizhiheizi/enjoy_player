/// Memoized JSON codecs for Craft 2.0 entry columns and wire payloads.
library;

import 'dart:convert';

import 'package:enjoy_player/core/cache/lru_store.dart';
import 'package:enjoy_player/core/json/json_cast.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry_types.dart';

final _highlightsDecodeMemo = L1Store<String, List<CraftHighlight>>(
  capacity: 512,
);

final _audioVariantsDecodeMemo =
    L1Store<String, Map<String, CraftAudioVariantMeta>>(capacity: 512);

final _contextRefDecodeMemo = L1Store<String, Map<String, dynamic>>(
  capacity: 512,
);

List<CraftHighlight> decodeCraftHighlightsJson(String raw) {
  if (raw.isEmpty) return const [];
  final cached = _highlightsDecodeMemo.peek(raw);
  if (cached != null) return cached;
  final decoded = _decodeCraftHighlightsJsonUncached(raw);
  _highlightsDecodeMemo.put(raw, decoded);
  return decoded;
}

List<CraftHighlight> _decodeCraftHighlightsJsonUncached(String raw) {
  try {
    return decodeCraftHighlightsDynamic(jsonDecode(raw));
  } on FormatException {
    return const [];
  }
}

List<CraftHighlight> decodeCraftHighlightsDynamic(dynamic value) {
  if (value is! List) return const [];
  final out = <CraftHighlight>[];
  for (final item in value) {
    final map = castJsonObjectOrNull(item);
    if (map != null) {
      final h = CraftHighlight.fromJson(map);
      if (h.phrase.isNotEmpty) out.add(h);
    }
  }
  return out;
}

Map<String, CraftAudioVariantMeta> decodeCraftAudioVariantsJson(String raw) {
  if (raw.isEmpty) return const {};
  final cached = _audioVariantsDecodeMemo.peek(raw);
  if (cached != null) return cached;
  final decoded = _decodeCraftAudioVariantsJsonUncached(raw);
  _audioVariantsDecodeMemo.put(raw, decoded);
  return decoded;
}

Map<String, CraftAudioVariantMeta> _decodeCraftAudioVariantsJsonUncached(
  String raw,
) {
  try {
    return decodeCraftAudioVariantsDynamic(jsonDecode(raw));
  } on FormatException {
    return const {};
  }
}

Map<String, CraftAudioVariantMeta> decodeCraftAudioVariantsDynamic(
  dynamic value,
) {
  final map = castJsonObjectOrNull(value);
  if (map == null) return const {};
  final out = <String, CraftAudioVariantMeta>{};
  map.forEach((key, v) {
    final metaMap = castJsonObjectOrNull(v);
    if (metaMap != null) {
      out[key] = CraftAudioVariantMeta.fromJson(metaMap);
    }
  });
  return out;
}

Map<String, dynamic> decodeCraftContextRefJson(String raw) {
  if (raw.isEmpty) return const {};
  final cached = _contextRefDecodeMemo.peek(raw);
  if (cached != null) return cached;
  final decoded = _decodeCraftContextRefJsonUncached(raw);
  _contextRefDecodeMemo.put(raw, decoded);
  return decoded;
}

Map<String, dynamic> _decodeCraftContextRefJsonUncached(String raw) {
  try {
    return decodeCraftContextRefDynamic(jsonDecode(raw));
  } on FormatException {
    return const {};
  }
}

Map<String, dynamic> decodeCraftContextRefDynamic(dynamic value) =>
    castJsonObjectOrNull(value) ?? const {};
