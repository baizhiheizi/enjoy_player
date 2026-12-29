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

bool craftFlatMapEquals<K, V>(Map<K, V> a, Map<K, V> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (final entry in a.entries) {
    if (!b.containsKey(entry.key) || b[entry.key] != entry.value) {
      return false;
    }
  }
  return true;
}

bool craftDeepJsonEquals(Object? a, Object? b) {
  if (identical(a, b)) return true;
  if (a is Map && b is Map) {
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      if (!b.containsKey(entry.key) ||
          !craftDeepJsonEquals(entry.value, b[entry.key])) {
        return false;
      }
    }
    return true;
  }
  if (a is List && b is List) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!craftDeepJsonEquals(a[i], b[i])) return false;
    }
    return true;
  }
  return a == b;
}

int craftDeepJsonHash(Object? value) {
  if (value is Map) {
    return Object.hashAllUnordered([
      for (final entry in value.entries)
        Object.hash(entry.key, craftDeepJsonHash(entry.value)),
    ]);
  }
  if (value is List) {
    return Object.hashAll([for (final item in value) craftDeepJsonHash(item)]);
  }
  return value.hashCode;
}
