/// Persistence for the offline sync queue (Dexie-aligned).
library;

import 'dart:math' as math;

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;

import 'package:enjoy_player/core/utils/stream_combine_latest.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/features/sync/data/sync_retry_queries.dart';
import 'package:enjoy_player/features/sync/domain/sync_queue_job.dart';
import 'package:enjoy_player/features/sync/domain/sync_queue_snapshot.dart';
import 'package:enjoy_player/features/sync/domain/sync_retry_policy.dart';

class SyncQueueRepository {
  /// [retryPolicy] supplies the threshold every predicate below derives
  /// from (issue #752); tests may inject one with a fake clock.
  SyncQueueRepository(this._db, {SyncRetryPolicy? retryPolicy})
    : _retryPolicy = retryPolicy ?? SyncRetryPolicy();

  final AppDatabase _db;

  /// Single source of the "permanently failed" threshold this repository's
  /// Drift predicates and the DAO `retryLimit` are written against.
  final SyncRetryPolicy _retryPolicy;

  /// Typed enqueue seam (issue #718): persists [job]'s wire columns with the
  /// same dedup / failed-state-preservation contract as [addOrUpsert].
  ///
  /// This is the only enqueue entry point feature code should use — the raw
  /// string API below exists for the sync feature internals (the drain's
  /// coalescing gate) and tests.
  Future<int> addJob(SyncQueueJob job) {
    final wire = job.encode();
    return addOrUpsert(
      entityType: wire.entityType,
      entityId: wire.entityId,
      action: wire.action,
      payloadJson: wire.payloadJson,
    );
  }

  /// Adds or refreshes a queue row for `(entityType, entityId, action)` via
  /// [SyncQueueDao.upsertQueueRow], advancing `createdAt` monotonically and
  /// preserving `retryCount`, `lastAttempt`, and `error`.
  @visibleForTesting
  Future<int> addOrUpsert({
    required String entityType,
    required String entityId,
    required String action,
    String? payloadJson,
    DateTime? createdAt,
  }) async {
    final row = await _db.syncQueueDao.upsertQueueRow(
      entityType: entityType,
      entityId: entityId,
      action: action,
      payloadJson: payloadJson,
      createdAt: createdAt,
    );
    return row.id;
  }

  /// Rows that may still be retried — `retryCount` below
  /// [SyncRetryPolicy.maxRetries], oldest first.
  Future<List<SyncQueueRow>> pendingItems({int limit = 500}) {
    return (_db.select(_db.syncQueue)
          ..where((t) => _retryPolicy.eligible(t.retryCount))
          ..orderBy([(t) => OrderingTerm.asc(t.createdAt)])
          ..limit(limit))
        .get();
  }

  /// Retryable rows whose backoff window has elapsed, filtered in SQL so rows
  /// stuck in backoff cannot cause head-of-line starvation beyond [limit].
  Future<List<SyncQueueRow>> eligibleItems({
    int limit = 500,
    SyncRetryPolicy? policy,
  }) async {
    final effective = policy ?? _retryPolicy;
    final now = effective.now();
    final upperCount = math.min(effective.maxRetries, 31);
    final collected = <SyncQueueRow>[];
    var offset = 0;

    while (collected.length < limit) {
      final batch =
          await (_db.select(_db.syncQueue)
                ..where((t) {
                  Expression<bool> backoffOk = t.lastAttempt.isNull();
                  // Drift stores DateTime as epoch seconds; floor monotonicity
                  // makes unjittered `now - baseDelay` a sound SQL superset.
                  for (var count = 0; count < upperCount; count++) {
                    final cutoff = now.subtract(
                      Duration(
                        milliseconds: math.min(
                          effective.maxBackoffMs,
                          effective.backoffDelayMs(count),
                        ),
                      ),
                    );
                    backoffOk =
                        backoffOk |
                        (t.retryCount.equals(count) &
                            t.lastAttempt.isSmallerOrEqualValue(cutoff));
                  }
                  // Keep creates/updates blocked while any retryable DELETE for
                  // the same entity remains queued (even if it is in backoff).
                  final del = _db.alias(_db.syncQueue, 'pending_del');
                  final hasBlockingDelete = existsQuery(
                    _db.selectOnly(del)
                      ..addColumns([del.id])
                      ..where(
                        del.entityType.equalsExp(t.entityType) &
                            del.entityId.equalsExp(t.entityId) &
                            del.action.equals('delete') &
                            effective.eligible(del.retryCount),
                      ),
                  );
                  final deleteOrderOk =
                      t.action.equals('delete') | hasBlockingDelete.not();
                  return effective.eligible(t.retryCount) &
                      backoffOk &
                      deleteOrderOk;
                })
                ..orderBy([(t) => OrderingTerm.asc(t.createdAt)])
                ..limit(limit, offset: offset))
              .get();
      if (batch.isEmpty) break;
      for (final row in batch) {
        if (effective.backoffElapsed(row)) {
          collected.add(row);
          if (collected.length >= limit) break;
        }
      }
      if (batch.length < limit) break;
      offset += batch.length;
    }

    return collected;
  }

  /// Retryable rows with a prior `lastAttempt`, ordered earliest first for
  /// scheduling the single retry timer.
  Future<List<SyncQueueRow>> waitingBackoffItems({
    int limit = 500,
    SyncRetryPolicy? policy,
  }) {
    final effective = policy ?? _retryPolicy;
    return (_db.select(_db.syncQueue)
          ..where(
            (t) => effective.eligible(t.retryCount) & t.lastAttempt.isNotNull(),
          )
          ..orderBy([(t) => OrderingTerm.asc(t.lastAttempt)])
          ..limit(limit))
        .get();
  }

  /// Live aggregate counts (`retryablePending`, `permanentlyFailed`) without loading rows or payloads.
  Stream<({int retryablePending, int permanentlyFailed})> watchCounts() {
    final threshold = _retryPolicy.maxRetries;
    return _db
        .customSelect(
          'SELECT '
          'COALESCE(SUM(CASE WHEN retry_count < ? THEN 1 ELSE 0 END), 0) AS retryable, '
          'COALESCE(SUM(CASE WHEN retry_count >= ? THEN 1 ELSE 0 END), 0) AS failed '
          'FROM sync_queue',
          variables: [Variable.withInt(threshold), Variable.withInt(threshold)],
          readsFrom: {_db.syncQueue},
        )
        .watchSingle()
        .map(
          (row) => (
            retryablePending: row.read<int>('retryable'),
            permanentlyFailed: row.read<int>('failed'),
          ),
        )
        .distinct();
  }

  Stream<List<SyncQueueRow>> _watchDetailRows(int detailLimit) {
    final q = _db.syncQueue;
    return (_db.selectOnly(q)
          ..addColumns([
            q.id,
            q.entityType,
            q.entityId,
            q.action,
            q.retryCount,
            q.lastAttempt,
            q.error,
            q.createdAt,
          ])
          ..orderBy([OrderingTerm.asc(q.createdAt)])
          ..limit(detailLimit))
        .watch()
        .map(
          (rows) => [
            for (final row in rows)
              SyncQueueRow(
                id: row.read(q.id)!,
                entityType: row.read(q.entityType)!,
                entityId: row.read(q.entityId)!,
                action: row.read(q.action)!,
                payloadJson: null,
                retryCount: row.read(q.retryCount)!,
                lastAttempt: row.read(q.lastAttempt),
                error: row.read(q.error),
                createdAt: row.read(q.createdAt)!,
              ),
          ],
        );
  }

  /// Maps a Drift [SyncQueueRow] into a pure domain [SyncQueueDetailItem].
  SyncQueueDetailItem toDetailItem(SyncQueueRow row) => SyncQueueDetailItem(
    id: row.id,
    entityType: row.entityType,
    entityId: row.entityId,
    action: row.action,
    retryCount: row.retryCount,
    lastAttempt: row.lastAttempt,
    error: row.error,
    createdAt: row.createdAt,
    isPermanentlyFailed: _retryPolicy.isPermanentlyFailed(row.retryCount),
  );

  /// Watch queue as pure domain snapshot items with precomputed failure state.
  Stream<SyncQueueSnapshot> watchDomainSnapshot({int detailLimit = 50}) {
    return combineLatest2(
      watchCounts(),
      _watchDetailRows(detailLimit),
      (counts, detail) => SyncQueueSnapshot(
        retryablePending: counts.retryablePending,
        permanentlyFailed: counts.permanentlyFailed,
        detailItems: [for (final row in detail) toDetailItem(row)],
      ),
    ).distinct();
  }

  Future<void> removeById(int id) => _db.syncQueueDao.deleteId(id);

  /// Removes [id] only when its `createdAt` watermark still equals
  /// [expectedCreatedAt]. Returns `true` when deleted.
  Future<bool> removeByIdIfWatermark(int id, DateTime expectedCreatedAt) => _db
      .syncQueueDao
      .deleteIfWatermark(id, expectedCreatedAt: expectedCreatedAt);

  /// Removes the row with [id] only if its stored `payload_json` (and optional
  /// [expectedCreatedAt] watermark) still match.
  Future<SyncQueueRow?> removeByIdIfPayload(
    int id,
    String expectedPayloadJson, {
    DateTime? expectedCreatedAt,
  }) => _db.transaction(() async {
    final row = await (_db.select(
      _db.syncQueue,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    if (row == null) return null;
    if (row.payloadJson != expectedPayloadJson) return null;
    if (expectedCreatedAt != null && row.createdAt != expectedCreatedAt) {
      return null;
    }
    await _db.syncQueueDao.deleteId(id);
    return row;
  });

  Future<void> markAttempted(
    int id, {
    String? error,
    DateTime? expectedCreatedAt,
  }) => _db.syncQueueDao.markAttempted(
    id,
    error: error,
    expectedCreatedAt: expectedCreatedAt,
  );

  /// Marks the row permanently failed by writing the policy's
  /// [SyncRetryPolicy.maxRetries] as its `retryCount`, so it agrees with
  /// [pendingItems] / [watchDomainSnapshot] / [resetFailed] by construction
  /// (issue #752).
  Future<void> markPermanentlyFailed(
    int id, {
    String? error,
    DateTime? expectedCreatedAt,
  }) => _db.syncQueueDao.markPermanentlyFailed(
    id,
    retryLimit: _retryPolicy.maxRetries,
    error: error,
    expectedCreatedAt: expectedCreatedAt,
  );

  /// Clears error state for permanently failed items so they retry again.
  ///
  /// Single bulk UPDATE returning the affected row count directly.
  Future<int> resetFailed() =>
      (_db.update(
        _db.syncQueue,
      )..where((t) => _retryPolicy.permanentlyFailed(t.retryCount))).write(
        const SyncQueueCompanion(
          retryCount: Value(0),
          error: Value(null),
          lastAttempt: Value(null),
        ),
      );
}
