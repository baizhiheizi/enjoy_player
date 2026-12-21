part of 'vocabulary_models.dart';

/// Local review audit row (never synced).
final class VocabularyReview {
  const VocabularyReview({
    required this.id,
    required this.vocabularyItemId,
    required this.rating,
    required this.at,
    required this.easeFactorBefore,
    required this.intervalBefore,
    required this.statusBefore,
    required this.reviewsCountBefore,
    required this.nextReviewAtBefore,
    this.lastReviewedAtBefore,
    this.syncStatus,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String vocabularyItemId;
  final VocabularyRating rating;
  final DateTime at;
  final double easeFactorBefore;
  final int intervalBefore;
  final VocabularyStatus statusBefore;
  final int reviewsCountBefore;
  final DateTime nextReviewAtBefore;
  final DateTime? lastReviewedAtBefore;
  final String? syncStatus;
  final DateTime createdAt;
  final DateTime updatedAt;
}

/// Result of [VocabularyRepository.addWithContext].
final class AddVocabularyResult {
  const AddVocabularyResult({
    required this.item,
    required this.context,
    required this.isNewContext,
    this.isNewItem = false,
  });

  final VocabularyItem item;
  final VocabularyContext context;
  final bool isNewContext;
  final bool isNewItem;
}

/// Result of [VocabularyRepository.addWord].
final class AddVocabularyWordResult {
  const AddVocabularyWordResult({
    required this.item,
    required this.created,
    this.sentenceAdded = false,
  });

  final bool sentenceAdded;

  final VocabularyItem item;

  /// `false` when the book already held [item] for the same language pair.
  final bool created;
}

/// Fields produced by [calculateNextReview] (web `ReviewUpdate`).
final class ReviewUpdate {
  const ReviewUpdate({
    required this.status,
    required this.easeFactor,
    required this.interval,
    required this.nextReviewAt,
    required this.reviewsCount,
    required this.lastReviewedAt,
  });

  final VocabularyStatus status;
  final double easeFactor;
  final int interval;
  final DateTime nextReviewAt;
  final int reviewsCount;
  final DateTime lastReviewedAt;
}
