/// Maps Worker long-form transcript payloads into [AsrResult].
library;

import 'package:enjoy_player/features/ai/domain/models/asr_long_form_models.dart';
import 'package:enjoy_player/features/ai/domain/models/asr_result.dart';

/// Convert a completed long-form job transcript into the Whisper-shaped
/// [AsrResult] consumed by [buildAsrTranscriptLines].
AsrResult mapLongFormTranscriptToAsrResult(AsrLongFormTranscript transcript) {
  final words = transcript.words
      .where((w) => w.word.trim().isNotEmpty)
      .toList();

  final segments = transcript.segments.map((s) {
    final segWords = s.words?.where((w) => w.word.trim().isNotEmpty).toList();
    return AsrSegment(
      start: s.start,
      end: s.end,
      text: s.text,
      words: segWords,
    );
  }).toList();

  List<AsrSegment>? outSegments = segments.isEmpty ? null : segments;
  if ((outSegments == null || outSegments.isEmpty) && words.isNotEmpty) {
    outSegments = [
      AsrSegment(
        start: words.first.start,
        end: words.last.end,
        text: transcript.text,
        words: words,
      ),
    ];
  }

  return AsrResult(
    text: transcript.text,
    language: transcript.language,
    duration: transcript.actualDurationSeconds,
    segments: outSegments,
  );
}
