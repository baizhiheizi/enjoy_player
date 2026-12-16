/// Persistable media vocabulary context from a resolved transcript span.
library;

import 'package:enjoy_player/data/subtitle/transcript_line.dart';
import 'package:enjoy_player/features/lookup/application/vocabulary_context_builder.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_models.dart';

/// Structured context for [VocabularyRepository.addWithContext].
final class MediaVocabularyContext {
  const MediaVocabularyContext({
    required this.text,
    required this.sourceType,
    required this.sourceId,
    required this.locator,
  });

  final String text;
  final VocabularySourceType sourceType;
  final String sourceId;
  final MediaLocator locator;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MediaVocabularyContext &&
          text == other.text &&
          sourceType == other.sourceType &&
          sourceId == other.sourceId &&
          locator == other.locator;

  @override
  int get hashCode => Object.hash(text, sourceType, sourceId, locator);
}

/// Maps a resolved [VocabularyContextSpan] onto text + media locator (ms).
MediaVocabularyContext? mediaVocabularyContextFromSpan({
  required VocabularyContextSpan? span,
  required List<TranscriptLine> lines,
  required VocabularySourceType sourceType,
  required String sourceId,
}) {
  if (span == null) return null;

  final startLine = lines[span.startLineIndex];
  final endLine = lines[span.endLineIndex];
  final startMs = startLine.startMs;
  final endMs = endLine.startMs + endLine.durationMs;
  final durationMs = (endMs - startMs).clamp(0, 1 << 31);

  return MediaVocabularyContext(
    text: span.text,
    sourceType: sourceType,
    sourceId: sourceId,
    locator: MediaLocator(start: startMs, duration: durationMs),
  );
}
