/// Readers for a recording's stored Azure assessment payload
/// (`RecordingRow.assessmentJson`).
library;

import 'dart:convert';

import 'package:azure_speech/azure_speech.dart';
import 'package:enjoy_player/core/json/gated_json_decode.dart';

AzurePronunciationAssessmentResult? _parseAssessmentJson(String raw) {
  final json = jsonDecode(raw);
  if (json is! Map<String, dynamic>) return null;
  return AzurePronunciationAssessmentResult.fromJson(json);
}

int? _parsePronScoreJson(String raw) {
  final m = jsonDecode(raw) as Map<String, dynamic>;
  final nb = m['NBest'] as List<dynamic>?;
  if (nb == null || nb.isEmpty) return null;
  final first = nb.first;
  if (first is! Map<String, dynamic>) return null;
  final pa = first['PronunciationAssessment'];
  if (pa is! Map<String, dynamic>) return null;
  final v = pa['PronScore'];
  if (v is num) return v.round();
  return null;
}

/// The typed `NBest` document in [raw], or null when [raw] is not one.
AzurePronunciationAssessmentResult? tryParseStoredAssessment(String raw) {
  try {
    return _parseAssessmentJson(raw);
  } on Object {
    return null;
  }
}

/// Async counterpart of [tryParseStoredAssessment] that moves payloads larger
/// than [kGatedJsonDecodeChars] off the UI isolate.
Future<AzurePronunciationAssessmentResult?> tryParseStoredAssessmentGated(
  String raw,
) async {
  try {
    return await decodeJsonGated(raw, decode: _parseAssessmentJson)
        as AzurePronunciationAssessmentResult?;
  } on Object {
    return null;
  }
}

/// The first hypothesis's `PronScore`, rounded; null when it is absent or not
/// a number. Reads that one field instead of building the typed tree, and
/// unlike [tryParseStoredAssessment] does not read a missing score as 0.
int? decodeStoredPronScore(String raw) {
  try {
    return _parsePronScoreJson(raw);
  } on Object {
    return null;
  }
}

/// Async counterpart of [decodeStoredPronScore] that moves payloads larger
/// than [kGatedJsonDecodeChars] off the UI isolate.
Future<int?> decodeStoredPronScoreGated(String raw) async {
  try {
    return await decodeJsonGated(raw, decode: _parsePronScoreJson) as int?;
  } on Object {
    return null;
  }
}
