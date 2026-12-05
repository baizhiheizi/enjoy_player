part of 'vocabulary_repository.dart';

extension _VocabularyRepositoryMappers on VocabularyRepository {
  VocabularyContextRow? _findDuplicateContext(
    List<VocabularyContextRow> existing, {
    MediaLocator? mediaLocator,
    EbookLocator? ebookLocator,
  }) {
    for (final ctx in existing) {
      final decoded = decodeLocatorFromDb(ctx.locatorJson);
      if (mediaLocator != null && decoded.media != null) {
        if (decoded.media!.start == mediaLocator.start &&
            decoded.media!.duration == mediaLocator.duration) {
          return ctx;
        }
      }
      if (ebookLocator != null && decoded.ebook != null) {
        if (stableEbookLocatorJson(decoded.ebook!) ==
            stableEbookLocatorJson(ebookLocator)) {
          return ctx;
        }
      }
    }
    return null;
  }

  VocabularyItem _itemFromRow(VocabularyItemRow row) => VocabularyItem(
    id: row.id,
    word: row.word,
    language: row.language,
    targetLanguage: row.targetLanguage,
    status: VocabularyStatus.fromWire(row.status),
    easeFactor: row.easeFactor,
    interval: row.interval,
    nextReviewAt: row.nextReviewAt,
    reviewsCount: row.reviewsCount,
    lastReviewedAt: row.lastReviewedAt,
    contextsCount: row.contextsCount,
    explanation: row.explanation,
    syncStatus: row.syncStatus,
    serverUpdatedAt: row.serverUpdatedAt,
    createdAt: row.createdAt,
    updatedAt: row.updatedAt,
  );

  VocabularyContext _contextFromRow(VocabularyContextRow row) {
    final decoded = decodeLocatorFromDb(row.locatorJson);
    return VocabularyContext(
      id: row.id,
      vocabularyItemId: row.vocabularyItemId,
      text: row.contextText,
      sourceType: VocabularySourceType.fromWire(row.sourceType),
      sourceId: row.sourceId,
      locator: decoded.media,
      ebookLocator: decoded.ebook,
      explanation: row.explanation,
      syncStatus: row.syncStatus,
      serverUpdatedAt: row.serverUpdatedAt,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
    );
  }
}
