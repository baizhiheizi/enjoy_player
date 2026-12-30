import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/features/sync/data/sync_queue_repository.dart';
import 'package:enjoy_player/features/sync/domain/sync_retry_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'SyncQueueRepository addOrUpsert refreshes existing composite row',
    () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final repo = SyncQueueRepository(db);

      final id1 = await repo.addOrUpsert(
        entityType: 'audio',
        entityId: 'a1',
        action: 'create',
        payloadJson: '{"x":1}',
      );
      await db.syncQueueDao.markAttempted(id1, error: 'fail');

      final id2 = await repo.addOrUpsert(
        entityType: 'audio',
        entityId: 'a1',
        action: 'create',
        payloadJson: '{"x":2}',
      );
      expect(id2, id1);

      final row = await (db.select(
        db.syncQueue,
      )..where((t) => t.id.equals(id1))).getSingle();
      expect(row.payloadJson, '{"x":2}');
      expect(row.retryCount, 1);
      expect(row.error, 'fail');
    },
  );

  test(
    'SyncQueueRepository addOrUpsert preserves a permanently failed row',
    () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final repo = SyncQueueRepository(db);
      final policy = SyncRetryPolicy();

      final id = await repo.addOrUpsert(
        entityType: 'audio',
        entityId: 'a1',
        action: 'create',
        payloadJson: '{"x":1}',
      );
      for (var i = 0; i < policy.maxRetries; i++) {
        await db.syncQueueDao.markAttempted(id, error: 'fail $i');
      }

      final id2 = await repo.addOrUpsert(
        entityType: 'audio',
        entityId: 'a1',
        action: 'create',
        payloadJson: '{"x":2}',
      );
      expect(id2, id);

      final row = await (db.select(
        db.syncQueue,
      )..where((t) => t.id.equals(id))).getSingle();
      expect(row.payloadJson, '{"x":2}');
      expect(row.retryCount, policy.maxRetries);
      expect(row.error, 'fail 4');
    },
  );

  test(
    'SyncQueueRepository.resetFailed re-arms permanently failed rows',
    () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final repo = SyncQueueRepository(db);
      final policy = SyncRetryPolicy();

      final id = await repo.addOrUpsert(
        entityType: 'audio',
        entityId: 'a1',
        action: 'create',
        payloadJson: '{"x":1}',
      );
      for (var i = 0; i < policy.maxRetries; i++) {
        await db.syncQueueDao.markAttempted(id, error: 'fail');
      }

      final n = await repo.resetFailed();
      expect(n, 1);

      final row = await (db.select(
        db.syncQueue,
      )..where((t) => t.id.equals(id))).getSingle();
      expect(row.retryCount, 0);
      expect(row.error, isNull);
      expect(row.lastAttempt, isNull);
    },
  );

  test('addOrUpsert is idempotent for the same composite key', () async {
    final db = AppDatabase(executor: NativeDatabase.memory());
    addTearDown(db.close);
    final repo = SyncQueueRepository(db);

    final id1 = await repo.addOrUpsert(
      entityType: 'audio',
      entityId: 'a1',
      action: 'create',
      payloadJson: '{"v":1}',
    );
    final id2 = await repo.addOrUpsert(
      entityType: 'audio',
      entityId: 'a1',
      action: 'create',
      payloadJson: '{"v":1}',
    );

    expect(id2, id1);
    final rows = await db.select(db.syncQueue).get();
    expect(rows, hasLength(1));
  });

  test('different actions on the same entity stay separate rows', () async {
    final db = AppDatabase(executor: NativeDatabase.memory());
    addTearDown(db.close);
    final repo = SyncQueueRepository(db);

    final createId = await repo.addOrUpsert(
      entityType: 'audio',
      entityId: 'a1',
      action: 'create',
      payloadJson: '{"v":1}',
    );
    final deleteId = await repo.addOrUpsert(
      entityType: 'audio',
      entityId: 'a1',
      action: 'delete',
    );

    expect(deleteId, isNot(createId));
    final rows = await db.select(db.syncQueue).get();
    expect(rows, hasLength(2));
  });

  test('per-user databases keep isolated sync queues', () async {
    final deviceGlobalDb = AppDatabase(executor: NativeDatabase.memory());
    addTearDown(deviceGlobalDb.close);
    final userDb = AppDatabase(
      executor: NativeDatabase.memory(),
      name: 'enjoy_player_user-test',
    );
    addTearDown(userDb.close);

    final deviceGlobalRepo = SyncQueueRepository(deviceGlobalDb);
    final userRepo = SyncQueueRepository(userDb);

    await deviceGlobalRepo.addOrUpsert(
      entityType: 'audio',
      entityId: 'device-global-only',
      action: 'create',
      payloadJson: '{}',
    );
    await userRepo.addOrUpsert(
      entityType: 'audio',
      entityId: 'user-only',
      action: 'create',
      payloadJson: '{}',
    );

    expect(
      await deviceGlobalDb.select(deviceGlobalDb.syncQueue).get(),
      hasLength(1),
    );
    expect(await userDb.select(userDb.syncQueue).get(), hasLength(1));
    expect(deviceGlobalDb.isDeviceGlobalDatabase, isTrue);
    expect(userDb.isDeviceGlobalDatabase, isFalse);

    final deviceGlobalRow = await deviceGlobalDb
        .select(deviceGlobalDb.syncQueue)
        .getSingle();
    final userRow = await userDb.select(userDb.syncQueue).getSingle();
    expect(deviceGlobalRow.entityId, 'device-global-only');
    expect(userRow.entityId, 'user-only');
  });

  test('watchSnapshot counts retryable vs permanently failed rows', () async {
    final db = AppDatabase(executor: NativeDatabase.memory());
    addTearDown(db.close);
    final repo = SyncQueueRepository(db);

    final retryableId = await repo.addOrUpsert(
      entityType: 'audio',
      entityId: 'retry',
      action: 'create',
    );
    final failedId = await repo.addOrUpsert(
      entityType: 'audio',
      entityId: 'failed',
      action: 'create',
    );
    await db.syncQueueDao.markAttempted(retryableId, error: 'once');
    for (var i = 0; i < SyncRetryPolicy().maxRetries; i++) {
      await db.syncQueueDao.markAttempted(failedId, error: 'fail');
    }

    final snapshot = await repo.watchDomainSnapshot().first;
    expect(snapshot.retryablePending, 1);
    expect(snapshot.permanentlyFailed, 1);
    expect(snapshot.isFullyCaughtUp, isFalse);
    expect(snapshot.detailItems, hasLength(2));
  });

  group('SyncQueueRepository concurrent addOrUpsert (issue #717 F4)', () {
    test('two concurrent addOrUpsert calls for the same composite key '
        'yield exactly one row', () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final repo = SyncQueueRepository(db);

      final results = await Future.wait([
        repo.addOrUpsert(
          entityType: 'video',
          entityId: 'dQw4w9WgXcQ/en',
          action: 'update',
          payloadJson: '{"v":1}',
        ),
        repo.addOrUpsert(
          entityType: 'video',
          entityId: 'dQw4w9WgXcQ/en',
          action: 'update',
          payloadJson: '{"v":2}',
        ),
      ]);

      expect(results[0], equals(results[1]));
      final rows = await db.select(db.syncQueue).get();
      expect(rows, hasLength(1));
      expect(rows.single.payloadJson, anyOf('{"v":1}', '{"v":2}'));
    });

    test(
      'concurrent addOrUpsert for different composite keys stays separate',
      () async {
        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        final repo = SyncQueueRepository(db);

        await Future.wait([
          repo.addOrUpsert(
            entityType: 'video',
            entityId: 'vid-A',
            action: 'update',
            payloadJson: '{"v":"A"}',
          ),
          repo.addOrUpsert(
            entityType: 'video',
            entityId: 'vid-B',
            action: 'update',
            payloadJson: '{"v":"B"}',
          ),
          repo.addOrUpsert(
            entityType: 'video',
            entityId: 'vid-A',
            action: 'delete',
            payloadJson: null,
          ),
        ]);

        final rows = await db.select(db.syncQueue).get();
        expect(rows, hasLength(3));
        expect(rows.map((r) => '${r.entityId}/${r.action}').toSet(), {
          'vid-A/update',
          'vid-B/update',
          'vid-A/delete',
        });
      },
    );
  });

  group('SyncQueueRepository injected retry policy (issue #752)', () {
    test(
      'a non-default maxRetries drives every threshold-derived decision',
      () async {
        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        final repo = SyncQueueRepository(
          db,
          retryPolicy: SyncRetryPolicy(maxRetries: 2),
        );

        Future<int> row(String entityId) => repo.addOrUpsert(
          entityType: 'audio',
          entityId: entityId,
          action: 'create',
        );
        Future<int> retryCountOf(int id) async => (await (db.select(
          db.syncQueue,
        )..where((t) => t.id.equals(id))).getSingle()).retryCount;

        final belowId = await row('below');
        await repo.markAttempted(belowId, error: 'once');
        final atThresholdId = await row('at-threshold');
        await repo.markAttempted(atThresholdId, error: 'once');
        await repo.markAttempted(atThresholdId, error: 'twice');
        final armedId = await row('armed');
        await repo.markPermanentlyFailed(armedId, error: 'fatal');

        expect(await retryCountOf(armedId), 2);

        expect((await repo.pendingItems()).map((r) => r.id), [belowId]);
        final snapshot = await repo.watchDomainSnapshot().first;
        expect(snapshot.retryablePending, 1);
        expect(snapshot.permanentlyFailed, 2);

        expect(await repo.resetFailed(), 2);
        expect(await retryCountOf(belowId), 1);
        expect(await retryCountOf(atThresholdId), 0);
        expect(await retryCountOf(armedId), 0);
      },
    );
  });

  group('SyncQueueRepository.removeByIdIfPayload (issue #717 F3)', () {
    test('removes the row and returns it when the payload matches', () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final repo = SyncQueueRepository(db);

      final id = await repo.addOrUpsert(
        entityType: 'video',
        entityId: 'dQw4w9WgXcQ/en',
        action: 'update',
        payloadJson: '{"v":1}',
      );

      final removed = await repo.removeByIdIfPayload(id, '{"v":1}');
      expect(removed, isNotNull);
      expect(removed!.id, id);
      expect(removed.payloadJson, '{"v":1}');
      expect(await db.select(db.syncQueue).get(), isEmpty);
    });

    test(
      'returns null and keeps the row when the payload has been refreshed',
      () async {
        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        final repo = SyncQueueRepository(db);

        final id = await repo.addOrUpsert(
          entityType: 'video',
          entityId: 'dQw4w9WgXcQ/en',
          action: 'update',
          payloadJson: '{"v":1}',
        );

        await repo.addOrUpsert(
          entityType: 'video',
          entityId: 'dQw4w9WgXcQ/en',
          action: 'update',
          payloadJson: '{"v":2}',
        );

        final removed = await repo.removeByIdIfPayload(id, '{"v":1}');
        expect(removed, isNull);
        final rows = await db.select(db.syncQueue).get();
        expect(rows, hasLength(1));
        expect(rows.single.payloadJson, '{"v":2}');
      },
    );

    test('returns null when the row is missing', () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final repo = SyncQueueRepository(db);

      final removed = await repo.removeByIdIfPayload(99999, '{"v":1}');
      expect(removed, isNull);
    });
  });

  test(
    'watchDomainSnapshot applies SQL detailLimit while keeping full counts',
    () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final repo = SyncQueueRepository(db);

      for (var i = 0; i < 4; i++) {
        await repo.addOrUpsert(
          entityType: 'video',
          entityId: 'v-$i',
          action: 'create',
          payloadJson: '{"large":"payload-$i"}',
        );
      }

      final snapshot = await repo.watchDomainSnapshot(detailLimit: 2).first;
      expect(snapshot.retryablePending, 4);
      expect(snapshot.permanentlyFailed, 0);
      expect(snapshot.detailItems, hasLength(2));
      for (final row in snapshot.detailItems) {
        expect(row.isPermanentlyFailed, isFalse);
      }
      expect(await repo.watchCounts().first, (
        retryablePending: 4,
        permanentlyFailed: 0,
      ));
    },
  );

  test(
    'eligibleItems skips rows still in backoff without head-of-line starvation',
    () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final now = DateTime.utc(2030, 1, 1, 0, 1, 0);
      final policy = SyncRetryPolicy(
        now: () => now,
        baseDelayMs: 5000,
        maxRetries: 5,
      );
      final repo = SyncQueueRepository(db, retryPolicy: policy);

      final backoffIds = <int>[];
      for (var i = 0; i < 4; i++) {
        final id = await repo.addOrUpsert(
          entityType: 'video',
          entityId: 'backoff-$i',
          action: 'delete',
          createdAt: now.subtract(Duration(seconds: 60 - i)),
        );
        backoffIds.add(id);
        await db.syncQueueDao.markAttempted(id, error: 'transient');
      }
      await db
          .into(db.syncQueue)
          .insert(
            SyncQueueCompanion.insert(
              entityType: 'video',
              entityId: 'fresh-after-backoff',
              action: 'delete',
              createdAt: now,
            ),
          );
      for (final id in backoffIds) {
        await (db.update(db.syncQueue)..where((t) => t.id.equals(id))).write(
          SyncQueueCompanion(
            retryCount: const Value(1),
            lastAttempt: Value(now.subtract(const Duration(seconds: 1))),
          ),
        );
      }

      final eligible = await repo.eligibleItems(limit: 2, policy: policy);
      expect(eligible.map((r) => r.entityId), ['fresh-after-backoff']);
    },
  );
}
