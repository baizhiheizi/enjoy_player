/// Synthesis port for the Craft flow (testable abstraction over TtsService).
library;

import 'dart:typed_data';

import 'package:enjoy_player/features/ai/domain/models/tts_result.dart';

/// Result of a synthesis call: audio bytes and format are guaranteed present.
class CraftSynthesisResult {
  const CraftSynthesisResult({
    required this.audioBytes,
    required this.format,
    this.wordBoundaries = const [],
  });

  final Uint8List audioBytes;
  final String format;
  final List<TtsWordBoundary> wordBoundaries;
}

/// Abstract synthesis interface consumed by [CraftController].
abstract interface class CraftSynthesizer {
  Future<CraftSynthesisResult> synthesize({
    required String text,
    required String language,
    String? voice,
  });
}
