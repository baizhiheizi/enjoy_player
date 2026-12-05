part of 'vocabulary_repository.dart';

extension _VocabularyRepositoryReview on VocabularyRepository {
  Future<VocabularyItem?> _markReviewed({
    required String itemId,
    required VocabularyRating rating,
    DateTime? now,
  }) async {
    final at = now ?? DateTime.now();
    return _db.transaction(() async {
      final row = await _db.vocabularyItemDao.getById(itemId);
      if (row == null) return null;

      final updates = calculateNextReview(
        easeFactor: row.easeFactor,
        interval: row.interval,
        reviewsCount: row.reviewsCount,
        status: VocabularyStatus.fromWire(row.status),
        rating: rating,
        now: at,
      );

      final reviewRow = VocabularyReviewRow(
        id: _uuid.v4(),
        vocabularyItemId: itemId,
        rating: rating.value,
        at: at,
        easeFactorBefore: row.easeFactor,
        intervalBefore: row.interval,
        statusBefore: row.status,
        reviewsCountBefore: row.reviewsCount,
        nextReviewAtBefore: row.nextReviewAt,
        lastReviewedAtBefore: row.lastReviewedAt,
        syncStatus: 'local',
        createdAt: at,
        updatedAt: at,
      );
      await _db.vocabularyReviewDao.insertRow(reviewRow);

      final updated = row.copyWith(
        status: updates.status.wire,
        easeFactor: updates.easeFactor,
        interval: updates.interval,
        nextReviewAt: updates.nextReviewAt,
        reviewsCount: updates.reviewsCount,
        lastReviewedAt: Value(updates.lastReviewedAt),
        updatedAt: at,
      );
      await _db.vocabularyItemDao.updateRow(updated);
      await enqueueSync?.call(
        SyncEntityType.vocabularyItem,
        itemId,
        SyncAction.update,
      );
      return _itemFromRow(updated);
    });
  }

  Future<VocabularyItem?> _undoLatestReview(String itemId) async {
    return _db.transaction(() async {
      final review = await _db.vocabularyReviewDao.latestForItem(itemId);
      if (review == null) return null;

      final row = await _db.vocabularyItemDao.getById(itemId);
      if (row == null) {
        await _db.vocabularyReviewDao.deleteById(review.id);
        return null;
      }

      final restoredRow = row.copyWith(
        easeFactor: review.easeFactorBefore,
        interval: review.intervalBefore,
        status: review.statusBefore,
        reviewsCount: review.reviewsCountBefore,
        nextReviewAt: review.nextReviewAtBefore,
        lastReviewedAt: Value(review.lastReviewedAtBefore),
        updatedAt: DateTime.now(),
      );
      await _db.vocabularyItemDao.updateRow(restoredRow);
      await _db.vocabularyReviewDao.deleteById(review.id);
      await enqueueSync?.call(
        SyncEntityType.vocabularyItem,
        itemId,
        SyncAction.update,
      );
      return _itemFromRow(restoredRow);
    });
  }

  Future<List<VocabularyItem>> _listDue({DateTime? now}) async {
    final at = now ?? DateTime.now();
    final rows = await _db.vocabularyItemDao.listDue(at);
    return rows.map(_itemFromRow).toList();
  }

  Stream<int> _watchDueCount() => _db.vocabularyItemDao.watchDueCount();
}
