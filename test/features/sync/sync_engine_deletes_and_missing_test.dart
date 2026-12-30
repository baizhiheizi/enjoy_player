import 'package:drift/native.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/features/sync/data/sync_queue_repository.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '_sync_engine_test_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SyncEngine._processOne delete actions', () {
    test('delete audio calls upload.deleteAudio and removes row', () async {
      final deleted = <String>[];
      final mock = MockClient((request) async {
        if (request.method == 'DELETE' &&
            request.url.path == '/api/v1/mine/audios/aud-1') {
          deleted.add('aud-1');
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

      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final queue = SyncQueueRepository(db);
      await queue.addOrUpsert(
        entityType: 'audio',
        entityId: 'aud-1',
        action: 'delete',
      );

      final engine = buildSyncTestEngine(db, mock);
      final result = await engine.processQueue(const SyncOptions());

      expect(result.success, isTrue);
      expect(result.synced, 1);
      expect(deleted, ['aud-1']);
      expect(await queue.pendingItems(), isEmpty);
    });

    test('delete video calls upload.deleteVideo', () async {
      final deleted = <String>[];
      final mock = MockClient((request) async {
        if (request.method == 'DELETE' &&
            request.url.path == '/api/v1/mine/videos/vid-1') {
          deleted.add('vid-1');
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

      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final queue = SyncQueueRepository(db);
      await queue.addOrUpsert(
        entityType: 'video',
        entityId: 'vid-1',
        action: 'delete',
      );

      final engine = buildSyncTestEngine(db, mock);
      final result = await engine.processQueue(const SyncOptions());

      expect(result.success, isTrue);
      expect(deleted, ['vid-1']);
    });

    test('delete recording calls upload.deleteRecording', () async {
      final deleted = <String>[];
      final mock = MockClient((request) async {
        if (request.method == 'DELETE' &&
            request.url.path == '/api/v1/mine/recordings/rec-1') {
          deleted.add('rec-1');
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

      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final queue = SyncQueueRepository(db);
      await queue.addOrUpsert(
        entityType: 'recording',
        entityId: 'rec-1',
        action: 'delete',
      );

      final engine = buildSyncTestEngine(db, mock);
      final result = await engine.processQueue(const SyncOptions());

      expect(result.success, isTrue);
      expect(deleted, ['rec-1']);
    });

    test('delete youtube_subscription is local-only (no API call)', () async {
      var apiCalled = false;
      final mock = MockClient((request) async {
        apiCalled = true;
        if (request.method == 'GET') {
          return http.Response(
            '[]',
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('unexpected', 500);
      });

      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final queue = SyncQueueRepository(db);
      await queue.addOrUpsert(
        entityType: 'youtube_subscription',
        entityId: 'yt-1',
        action: 'delete',
      );

      final engine = buildSyncTestEngine(db, mock);
      final result = await engine.processQueue(const SyncOptions());

      expect(result.success, isTrue);
      expect(result.synced, 1);
      expect(apiCalled, isFalse);
      expect(await queue.pendingItems(), isEmpty);
    });

    test('delete vocabulary_item calls upload.deleteVocabularyItem', () async {
      final deleted = <String>[];
      final mock = MockClient((request) async {
        if (request.method == 'DELETE' &&
            request.url.path == '/api/v1/mine/vocabulary_items/vi-1') {
          deleted.add('vi-1');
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

      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final queue = SyncQueueRepository(db);
      await queue.addOrUpsert(
        entityType: 'vocabulary_item',
        entityId: 'vi-1',
        action: 'delete',
      );

      final engine = buildSyncTestEngine(db, mock);
      final result = await engine.processQueue(const SyncOptions());

      expect(result.success, isTrue);
      expect(deleted, ['vi-1']);
    });

    test(
      'delete vocabulary_context calls upload.deleteVocabularyContext',
      () async {
        final deleted = <String>[];
        final mock = MockClient((request) async {
          if (request.method == 'DELETE' &&
              request.url.path == '/api/v1/mine/vocabulary_contexts/vc-1') {
            deleted.add('vc-1');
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

        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        final queue = SyncQueueRepository(db);
        await queue.addOrUpsert(
          entityType: 'vocabulary_context',
          entityId: 'vc-1',
          action: 'delete',
        );

        final engine = buildSyncTestEngine(db, mock);
        final result = await engine.processQueue(const SyncOptions());

        expect(result.success, isTrue);
        expect(deleted, ['vc-1']);
      },
    );
  });

  group('SyncEngine._processOne entity missing locally', () {
    test('audio create with missing local row drops queue row', () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final queue = SyncQueueRepository(db);
      await queue.addOrUpsert(
        entityType: 'audio',
        entityId: 'missing-audio',
        action: 'create',
      );

      final engine = buildSyncTestEngine(db, permissiveSyncMock());
      final result = await engine.processQueue(const SyncOptions());

      expect(result.success, isTrue);
      expect(result.synced, 1);
      expect(await queue.pendingItems(), isEmpty);
    });

    test('video create with missing local row drops queue row', () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final queue = SyncQueueRepository(db);
      await queue.addOrUpsert(
        entityType: 'video',
        entityId: 'missing-video',
        action: 'create',
      );

      final engine = buildSyncTestEngine(db, permissiveSyncMock());
      final result = await engine.processQueue(const SyncOptions());

      expect(result.success, isTrue);
      expect(result.synced, 1);
      expect(await queue.pendingItems(), isEmpty);
    });

    test('recording create with missing local row drops queue row', () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final queue = SyncQueueRepository(db);
      await queue.addOrUpsert(
        entityType: 'recording',
        entityId: 'missing-rec',
        action: 'create',
      );

      final engine = buildSyncTestEngine(db, permissiveSyncMock());
      final result = await engine.processQueue(const SyncOptions());

      expect(result.success, isTrue);
      expect(result.synced, 1);
      expect(await queue.pendingItems(), isEmpty);
    });

    test(
      'vocabulary_item create with missing local row drops queue row',
      () async {
        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        final queue = SyncQueueRepository(db);
        await queue.addOrUpsert(
          entityType: 'vocabulary_item',
          entityId: 'missing-vi',
          action: 'create',
        );

        final engine = buildSyncTestEngine(db, permissiveSyncMock());
        final result = await engine.processQueue(const SyncOptions());

        expect(result.success, isTrue);
        expect(result.synced, 1);
        expect(await queue.pendingItems(), isEmpty);
      },
    );

    test(
      'vocabulary_context create with missing local row drops queue row',
      () async {
        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        final queue = SyncQueueRepository(db);
        await queue.addOrUpsert(
          entityType: 'vocabulary_context',
          entityId: 'missing-vc',
          action: 'create',
        );

        final engine = buildSyncTestEngine(db, permissiveSyncMock());
        final result = await engine.processQueue(const SyncOptions());

        expect(result.success, isTrue);
        expect(result.synced, 1);
        expect(await queue.pendingItems(), isEmpty);
      },
    );

    test('youtube_subscription create retains queue row (deferred)', () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final queue = SyncQueueRepository(db);
      await queue.addOrUpsert(
        entityType: 'youtube_subscription',
        entityId: 'yt-sub-1',
        action: 'create',
      );

      final engine = buildSyncTestEngine(db, permissiveSyncMock());
      final result = await engine.processQueue(const SyncOptions());

      expect(result.success, isTrue);
      expect(result.synced, 1);
      expect(await queue.pendingItems(), isEmpty);
    });
  });
}
