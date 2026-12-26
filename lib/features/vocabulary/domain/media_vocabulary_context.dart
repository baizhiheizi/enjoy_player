/// Pure domain model for persistable media vocabulary context.
library;

import 'package:enjoy_player/features/vocabulary/domain/vocabulary_models.dart';

/// Structured context for `VocabularyRepository.addWithContext`.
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
