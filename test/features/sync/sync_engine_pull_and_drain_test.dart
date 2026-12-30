import 'dart:async';
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/settings_keys.dart';
import 'package:enjoy_player/features/sync/application/sync_engine.dart';
import 'package:enjoy_player/features/sync/data/sync_queue_repository.dart';
import 'package:enjoy_player/features/sync/domain/sync_retry_policy.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '_sync_engine_test_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('syncActionProcessOrder', () {
    test('returns expected ordering values', () {
      expect(syncActionProcessOrder('delete'), 0);
      expect(syncActionProcessOrder('update'), 1);
      expect(syncActionProcessOrder('create'), 2);
      expect(syncActionProcessOrder('unknown'), 3);
    });
  });

  group('SyncEngine.fullSync', () {
    test('merges queue drain and vocabulary pull results', () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final engine = buildSyncTestEngine(db, permissiveSyncMock());

      final result = await engine.fullSync(const SyncOptions());
      expect(result.success, isTrue);
      expect(result.synced, 0);
      expect(result.failed, 0);
    });
  });

  group('SyncEngine.pullVocabulary', () {
    test('returns merged result from items and contexts downloads', () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final engine = buildSyncTestEngine(db, permissiveSyncMock());

      final result = await engine.pullVocabulary();
      expect(result.success, isTrue);
    });

    test(
      'full sync shares the incremental pull before a fresh cursor restart',
      () async {
        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        const initialCursor = '2026-01-01T00:00:00.000Z';
        const incrementalCursor = '2026-01-02T00:00:00.000Z';
        const freshCursor = '2026-01-03T00:00:00.000Z';
        final cursorKeys = [
          SettingsKeys.syncCursorVocabularyItem,
          SettingsKeys.syncCursorVocabularyContext,
        ];
        await db.settingsDao.writeSetting(
          SettingsKeys.syncVocabularyCursorRepairV2,
          '1',
        );
        for (final key in cursorKeys) {
          await db.settingsDao.writeSetting(key, initialCursor);
        }
        await SyncQueueRepository(db).addOrUpsert(
          entityType: 'video',
          entityId: 'queued-delete',
          action: 'delete',
        );

        final incrementalStarted = Completer<void>();
        final releaseIncremental = Completer<void>();
        final uploadStarted = Completer<void>();
        final releaseUpload = Completer<void>();
        final requests = {'items': <String?>[], 'contexts': <String?>[]};
        var incrementalFeedsStarted = 0;
        final mock = MockClient((request) async {
          const headers = {'content-type': 'application/json'};
          if (request.method == 'DELETE') {
            uploadStarted.complete();
            await releaseUpload.future;
            return http.Response('{}', 200, headers: headers);
          }
          final feed = request.url.path.endsWith('vocabulary_items')
              ? 'items'
              : 'contexts';
          final cursors = requests[feed]!;
          cursors.add(request.url.queryParameters['updated_after']);
          final requestNumber = cursors.length;
          if (requestNumber == 1) {
            if (++incrementalFeedsStarted == 2) incrementalStarted.complete();
            await releaseIncremental.future;
          } else if (requestNumber == 2) {
            expect(await db.vocabularyItemDao.getById('items-1'), isNotNull);
            expect(
              await db.vocabularyContextDao.getById('contexts-1'),
              isNotNull,
            );
          } else {
            return http.Response('[]', 200, headers: headers);
          }
          return http.Response(
            jsonEncode([
              {
                'id': '$feed-$requestNumber',
                'vocabulary_item_id': 'items-$requestNumber',
                'updated_at': requestNumber == 1
                    ? incrementalCursor
                    : freshCursor,
              },
            ]),
            200,
            headers: headers,
          );
        });

        final engine = buildSyncTestEngine(db, mock);
        final rebuiltEngine = buildSyncTestEngine(db, mock);
        final full = engine.fullSync(const SyncOptions());
        try {
          await uploadStarted.future;
          releaseUpload.complete();
          await incrementalStarted.future;
          final refresh = engine.pullVocabulary();
          final fresh = rebuiltEngine.pullVocabularyFresh();
          final following = rebuiltEngine.pullVocabulary();
          releaseIncremental.complete();

          expect((await refresh).synced, 2);
          expect((await fresh).synced, 2);
          expect((await following).success, isTrue);
          for (final cursors in requests.values) {
            expect(cursors, [initialCursor, null, freshCursor]);
          }
          for (final key in cursorKeys) {
            expect(await db.settingsDao.readSetting(key), freshCursor);
          }
        } finally {
          if (!releaseUpload.isCompleted) releaseUpload.complete();
          if (!releaseIncremental.isCompleted) releaseIncremental.complete();
        }
        expect((await full).synced, 3);
      },
    );
  });

  group('SyncEngine.pullVocabularyFresh', () {
    test('returns merged result from fresh vocabulary download', () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final engine = buildSyncTestEngine(db, permissiveSyncMock());

      final result = await engine.pullVocabularyFresh();
      expect(result.success, isTrue);
    });
  });

  group('SyncEngine._drainOnce resetFailed', () {
    test('resets permanently failed rows before processing', () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final queue = SyncQueueRepository(db);

      final id = await queue.addOrUpsert(
        entityType: 'video',
        entityId: 'v-reset',
        action: 'delete',
      );
      await queue.markPermanentlyFailed(id, error: 'old error');

      final row = await (db.select(
        db.syncQueue,
      )..where((t) => t.id.equals(id))).getSingle();
      expect(row.retryCount, SyncRetryPolicy().maxRetries);

      final engine = buildSyncTestEngine(db, permissiveSyncMock());
      final result = await engine.processQueue(
        const SyncOptions(resetFailed: true),
      );

      expect(result.success, isTrue);
      expect(await queue.pendingItems(), isEmpty);
    });
  });

  group('SyncEngine._processOne unknown type/action', () {
    test('removes queue row with unknown entityType', () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final queue = SyncQueueRepository(db);

      await db
          .into(db.syncQueue)
          .insert(
            SyncQueueCompanion.insert(
              entityType: 'bogus_type',
              entityId: 'x1',
              action: 'create',
              createdAt: DateTime.now(),
            ),
          );

      final engine = buildSyncTestEngine(db, permissiveSyncMock());
      final result = await engine.processQueue(const SyncOptions());

      expect(result.success, isTrue);
      expect(result.synced, 0);
      expect(await queue.pendingItems(), hasLength(1));
    });

    test('removes queue row with unknown action', () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final queue = SyncQueueRepository(db);

      await db
          .into(db.syncQueue)
          .insert(
            SyncQueueCompanion.insert(
              entityType: 'audio',
              entityId: 'a1',
              action: 'bogus_action',
              createdAt: DateTime.now(),
            ),
          );

      final engine = buildSyncTestEngine(db, permissiveSyncMock());
      final result = await engine.processQueue(const SyncOptions());

      expect(result.success, isTrue);
      expect(result.synced, 1);
      expect(await queue.pendingItems(), isEmpty);
    });
  });

  group('SyncEngine.processQueue coalescing', () {
    test(
      'second caller coalesces onto in-flight drain and gets same result',
      () async {
        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        final queue = SyncQueueRepository(db);

        await queue.addOrUpsert(
          entityType: 'video',
          entityId: 'v-coal-1',
          action: 'delete',
        );
        await queue.addOrUpsert(
          entityType: 'video',
          entityId: 'v-coal-2',
          action: 'delete',
        );

        var deleteCount = 0;
        final started = Completer<void>();
        final release = Completer<void>();
        final mock = MockClient((request) async {
          if (request.method == 'DELETE') {
            deleteCount++;
            if (!started.isCompleted) started.complete();
            await release.future;
            return http.Response(
              '{}',
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (request.method == 'GET') {
            return http.Response(
              '[]',
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('unexpected', 500);
        });

        final engine = buildSyncTestEngine(db, mock);

        final first = engine.processQueue(const SyncOptions());
        await started.future;

        final second = engine.processQueue(const SyncOptions());

        release.complete();
        final results = await Future.wait([first, second]);
        expect(identical(results[0], results[1]), isTrue);
        expect(results[0].success, isTrue);
        expect(await queue.pendingItems(), isEmpty);
        expect(deleteCount, 2);
      },
    );
  });
}
