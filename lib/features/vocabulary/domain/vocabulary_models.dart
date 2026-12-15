/// Domain models for the local-first vocabulary / SRS feature.
///
/// Wire values match Enjoy web (`apps/web/src/types/db/vocabulary-*.ts`).
library;

import 'package:enjoy_player/features/vocabulary/domain/vocabulary_model_types.dart';

export 'package:enjoy_player/features/vocabulary/domain/vocabulary_model_types.dart';

part 'vocabulary_review_models.dart';

/// Word-level SRS entity. One row per `(normalizedWord, language, targetLanguage)`.
final class VocabularyItem {
  const VocabularyItem({
    required this.id,
    required this.word,
    required this.language,
    required this.targetLanguage,
    required this.status,
    required this.easeFactor,
    required this.interval,
    required this.nextReviewAt,
    required this.reviewsCount,
    this.lastReviewedAt,
    required this.contextsCount,
    this.explanation,
    this.syncStatus,
    this.serverUpdatedAt,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String word;
  final String language;
  final String targetLanguage;
  final VocabularyStatus status;
  final double easeFactor;
  final int interval;
  final DateTime nextReviewAt;
  final int reviewsCount;
  final DateTime? lastReviewedAt;
  final int contextsCount;

  /// Cached dictionary JSON (opaque string for now).
  final String? explanation;
  final String? syncStatus;
  final DateTime? serverUpdatedAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  VocabularyItem copyWith({
    String? id,
    String? word,
    String? language,
    String? targetLanguage,
    VocabularyStatus? status,
    double? easeFactor,
    int? interval,
    DateTime? nextReviewAt,
    int? reviewsCount,
    DateTime? lastReviewedAt,
    bool clearLastReviewedAt = false,
    int? contextsCount,
    String? explanation,
    String? syncStatus,
    DateTime? serverUpdatedAt,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return VocabularyItem(
      id: id ?? this.id,
      word: word ?? this.word,
      language: language ?? this.language,
      targetLanguage: targetLanguage ?? this.targetLanguage,
      status: status ?? this.status,
      easeFactor: easeFactor ?? this.easeFactor,
      interval: interval ?? this.interval,
      nextReviewAt: nextReviewAt ?? this.nextReviewAt,
      reviewsCount: reviewsCount ?? this.reviewsCount,
      lastReviewedAt: clearLastReviewedAt
          ? null
          : (lastReviewedAt ?? this.lastReviewedAt),
      contextsCount: contextsCount ?? this.contextsCount,
      explanation: explanation ?? this.explanation,
      syncStatus: syncStatus ?? this.syncStatus,
      serverUpdatedAt: serverUpdatedAt ?? this.serverUpdatedAt,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is VocabularyItem &&
          other.id == id &&
          other.word == word &&
          other.language == language &&
          other.targetLanguage == targetLanguage &&
          other.status == status &&
          other.easeFactor == easeFactor &&
          other.interval == interval &&
          other.nextReviewAt == nextReviewAt &&
          other.reviewsCount == reviewsCount &&
          other.lastReviewedAt == lastReviewedAt &&
          other.contextsCount == contextsCount &&
          other.explanation == explanation &&
          other.syncStatus == syncStatus &&
          other.serverUpdatedAt == serverUpdatedAt &&
          other.createdAt == createdAt &&
          other.updatedAt == updatedAt;

  @override
  int get hashCode => Object.hash(
    id,
    word,
    language,
    targetLanguage,
    status,
    easeFactor,
    interval,
    nextReviewAt,
    reviewsCount,
    lastReviewedAt,
    contextsCount,
    explanation,
    syncStatus,
    serverUpdatedAt,
    createdAt,
    updatedAt,
  );
}

/// Appearance of a word in media / ebook.
final class VocabularyContext {
  const VocabularyContext({
    required this.id,
    required this.vocabularyItemId,
    required this.text,
    required this.sourceType,
    required this.sourceId,
    required this.locator,
    this.ebookLocator,
    this.explanation,
    this.syncStatus,
    this.serverUpdatedAt,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String vocabularyItemId;
  final String text;
  final VocabularySourceType sourceType;
  final String sourceId;

  /// Set when [sourceType] is video/audio.
  final MediaLocator? locator;

  /// Set when [sourceType] is ebook (schema-ready).
  final EbookLocator? ebookLocator;

  final String? explanation;
  final String? syncStatus;
  final DateTime? serverUpdatedAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  VocabularyContext copyWith({
    String? id,
    String? vocabularyItemId,
    String? text,
    VocabularySourceType? sourceType,
    String? sourceId,
    MediaLocator? locator,
    EbookLocator? ebookLocator,
    String? explanation,
    bool clearExplanation = false,
    String? syncStatus,
    DateTime? serverUpdatedAt,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return VocabularyContext(
      id: id ?? this.id,
      vocabularyItemId: vocabularyItemId ?? this.vocabularyItemId,
      text: text ?? this.text,
      sourceType: sourceType ?? this.sourceType,
      sourceId: sourceId ?? this.sourceId,
      locator: locator ?? this.locator,
      ebookLocator: ebookLocator ?? this.ebookLocator,
      explanation: clearExplanation ? null : (explanation ?? this.explanation),
      syncStatus: syncStatus ?? this.syncStatus,
      serverUpdatedAt: serverUpdatedAt ?? this.serverUpdatedAt,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
