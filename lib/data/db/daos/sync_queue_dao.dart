import 'package:drift/drift.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/tables/sync_queue.dart';

part 'sync_queue_dao.g.dart';

@DriftAccessor(tables: [SyncQueue])
class SyncQueueDao extends DatabaseAccessor<AppDatabase>
    with _$SyncQueueDaoMixin {
  SyncQueueDao(super.db);

  /// Inserts a new row into `sync_queue` and returns its auto-generated id.
  ///
  /// Throws on a `(entity_type, entity_id, action)` uniqueness conflict when
  /// `idx_sync_queue_entity_action` is present. Callers wanting upsert
  /// semantics must use `SyncQueueRepository.addOrUpsert`.
  Future<int> enqueue({
    required String entityType,
    required String entityId,
    required String action,
    String? payloadJson,
  }) => into(syncQueue).insert(
    SyncQueueCompanion.insert(
      entityType: entityType,
      entityId: entityId,
      action: action,
      payloadJson: Value(payloadJson),
      createdAt: DateTime.now(),
    ),
  );

  Future<List<SyncQueueRow>> peekBatch({int limit = 50}) =>
      (select(syncQueue)
            ..orderBy([(t) => OrderingTerm.asc(t.createdAt)])
            ..limit(limit))
          .get();

  /// Increments `retry_count` and stamps `last_attempt` + `error` in a
  /// single set-based UPDATE — no SELECT round-trip (issue #468).
  ///
  /// When [expectedCreatedAt] is supplied, skips the update if a newer edit
  /// has already advanced the row's watermark.
  Future<void> markAttempted(
    int id, {
    String? error,
    DateTime? expectedCreatedAt,
  }) async {
    final whereWatermark = expectedCreatedAt == null
        ? ''
        : ' AND created_at = ?';
    final variables = <Variable<Object>>[
      Variable.withDateTime(DateTime.now()),
      if (error != null) Variable.withString(error),
      Variable.withInt(id),
      if (expectedCreatedAt != null) Variable.withDateTime(expectedCreatedAt),
    ];
    final errorClause = error == null ? 'error = NULL' : 'error = ?';
    await customUpdate(
      'UPDATE sync_queue SET retry_count = retry_count + 1, '
      'last_attempt = ?, $errorClause WHERE id = ?$whereWatermark',
      variables: variables,
      updates: {syncQueue},
    );
  }

  /// Sets the row's `retry_count` to [retryLimit] so it is no
  /// longer eligible for retry. Direct UPDATE — no SELECT round-trip
  /// (issue #468).
  ///
  /// When [expectedCreatedAt] is supplied, skips the update if a newer edit
  /// has already advanced the row's watermark.
  ///
  /// The caller supplies the limit from its `SyncRetryPolicy`
  /// (issue #752) — this layer must not import `lib/features`, so the
  /// threshold lives with the feature, not here.
  Future<void> markPermanentlyFailed(
    int id, {
    required int retryLimit,
    String? error,
    DateTime? expectedCreatedAt,
  }) async {
    await (update(syncQueue)..where((t) {
          final matchId = t.id.equals(id);
          return expectedCreatedAt == null
              ? matchId
              : matchId & t.createdAt.equals(expectedCreatedAt);
        }))
        .write(
          SyncQueueCompanion(
            retryCount: Value(retryLimit),
            lastAttempt: Value(DateTime.now()),
            error: Value(error),
          ),
        );
  }

  /// Inserts or refreshes a queue row on `(entity_type, entity_id, action)`,
  /// monotonically advancing `created_at` even within the same second.
  Future<SyncQueueRow> upsertQueueRow({
    required String entityType,
    required String entityId,
    required String action,
    String? payloadJson,
    DateTime? createdAt,
  }) => into(syncQueue).insertReturning(
    SyncQueueCompanion.insert(
      entityType: entityType,
      entityId: entityId,
      action: action,
      payloadJson: Value(payloadJson),
      createdAt: createdAt ?? DateTime.now(),
    ),
    onConflict: DoUpdate(
      (_) => SyncQueueCompanion.custom(
        payloadJson: Variable<String>(payloadJson),
        createdAt: const CustomExpression<DateTime>(
          'CASE WHEN sync_queue.created_at >= excluded.created_at '
          'THEN sync_queue.created_at + 1 ELSE excluded.created_at END',
        ),
      ),
      target: [syncQueue.entityType, syncQueue.entityId, syncQueue.action],
    ),
  );

  /// Deletes the queue row [id] only if its `created_at` watermark still
  /// equals [expectedCreatedAt]. Returns `true` when deleted.
  Future<bool> deleteIfWatermark(
    int id, {
    required DateTime expectedCreatedAt,
  }) async {
    final deleted =
        await (delete(syncQueue)..where(
              (t) => t.id.equals(id) & t.createdAt.equals(expectedCreatedAt),
            ))
            .go();
    return deleted > 0;
  }

  Future<void> deleteId(int id) =>
      (delete(syncQueue)..where((t) => t.id.equals(id))).go();
}
