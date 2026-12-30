/// Shared wire helpers for sync serializers.
library;

import 'dart:convert';

import 'package:enjoy_player/core/json/gated_json_decode.dart';
import 'package:enjoy_player/core/logging/log.dart';

final _log = logNamed('sync.serializers');

DateTime? parseIsoDate(Object? value) {
  if (value == null) return null;
  if (value is DateTime) return value;
  return DateTime.tryParse(value.toString());
}

DateTime requireIsoDate(Object? value, DateTime fallback) =>
    parseIsoDate(value) ?? fallback;

/// Newest `updatedAt` in a downloaded page, as a UTC ISO cursor value; null
/// when no row carries a parseable timestamp, so the caller keeps the
/// previous cursor.
String? maxUpdatedAtIso(List<Map<String, dynamic>> batch) {
  DateTime? max;
  for (final m in batch) {
    final t = parseIsoDate(m['updatedAt']);
    if (t != null && (max == null || t.isAfter(max))) {
      max = t;
    }
  }
  if (max == null && batch.isNotEmpty) {
    _log.warning(
      '${batch.length} downloaded rows carry no parseable updatedAt; '
      'the entity cursor stays put and the same window re-fetches',
    );
  }
  return max?.toUtc().toIso8601String();
}

/// Server jsonb columns arrive as objects; rows store JSON text.
String? jsonTextFromWire(Object? value) {
  if (value == null) return null;
  if (value is String) return value;
  return jsonEncode(value);
}

/// Decodes JSON text for a jsonb wire column; null when absent/undecodable.
Object? jsonValueFromText(String? text) {
  if (text == null || text.isEmpty) return null;
  try {
    return jsonDecode(text);
  } on FormatException {
    return null;
  }
}

/// Async counterpart of [jsonValueFromText] that decodes payloads larger than
/// [kGatedJsonDecodeChars] off the UI isolate.
Future<Object?> jsonValueFromTextGated(String? text) async {
  if (text == null || text.isEmpty) return null;
  try {
    return await decodeJsonGated(text);
  } on FormatException {
    return null;
  }
}

int durationSecondsFromJson(Map<String, dynamic> json) {
  final v = json['durationSeconds'] ?? json['duration'];
  if (v is int) return v;
  if (v is num) return v.round();
  return 0;
}

Map<String, dynamic> unwrapEntity(Map<String, dynamic> response, String key) {
  final inner = response[key];
  if (inner is Map<String, dynamic>) return inner;
  if (inner is Map) return Map<String, dynamic>.from(inner);
  return response;
}
