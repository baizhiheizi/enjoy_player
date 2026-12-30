import 'dart:convert';

import 'package:drift/native.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/features/sync/data/sync_queue_repository.dart';
import 'package:enjoy_player/features/sync/domain/sync_retry_policy.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '_sync_engine_test_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SyncEngine._processOne error handling', () {
    test('generic upload error marks row as attempted', () async {
      final mock = MockClient((request) async {
        if (request.method == 'POST') {
          return http.Response(
            '{"error": "server error"}',
            500,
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

      final now = DateTime.utc(2026, 1, 1);
      await db.audioDao.insertRow(
        AudioRow(
          id: 'aud-err',
          aid: 'aid-1',
          provider: 'user',
          title: 'Test',
          description: null,
          thumbnailUrl: null,
          durationSeconds: 10,
          language: 'en',
          translationKey: null,
          sourceText: null,
          voice: null,
          source: null,
          localUri: null,
          md5: null,
          size: null,
          localMtimeMs: null,
          mediaUrl: null,
          syncStatus: 'pending',
          serverUpdatedAt: null,
          createdAt: now,
          updatedAt: now,
        ),
      );
      await queue.addOrUpsert(
        entityType: 'audio',
        entityId: 'aud-err',
        action: 'create',
      );

      final engine = buildSyncTestEngine(db, mock);
      final result = await engine.processQueue(const SyncOptions());

      expect(result.success, isFalse);
      expect(result.failed, 1);
      final pending = await queue.pendingItems();
      expect(pending, hasLength(1));
      expect(pending.first.retryCount, 1);
      expect(pending.first.error, isNotNull);
    });

    test('SyncDuplicateMissingError marks row permanently failed', () async {
      final mock = MockClient((request) async {
        if (request.method == 'POST' &&
            request.url.path == '/api/v1/mine/audios') {
          return http.Response(
            '{"error": "Audio already exists"}',
            409,
            headers: {'content-type': 'application/json'},
          );
        }
        if (request.method == 'GET' &&
            request.url.path == '/api/v1/mine/audios/aud-dup') {
          return http.Response(
            '{"error": "not found"}',
            404,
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

      final now = DateTime.utc(2026, 1, 1);
      await db.audioDao.insertRow(
        AudioRow(
          id: 'aud-dup',
          aid: 'aid-dup',
          provider: 'user',
          title: 'Dup',
          description: null,
          thumbnailUrl: null,
          durationSeconds: 5,
          language: 'en',
          translationKey: null,
          sourceText: null,
          voice: null,
          source: null,
          localUri: null,
          md5: null,
          size: null,
          localMtimeMs: null,
          mediaUrl: null,
          syncStatus: 'pending',
          serverUpdatedAt: null,
          createdAt: now,
          updatedAt: now,
        ),
      );
      await queue.addOrUpsert(
        entityType: 'audio',
        entityId: 'aud-dup',
        action: 'create',
      );

      final engine = buildSyncTestEngine(db, mock);
      final result = await engine.processQueue(const SyncOptions());

      expect(result.success, isFalse);
      expect(result.failed, 1);
      final pending = await queue.pendingItems();
      expect(pending, isEmpty);
      final allRows = await db.select(db.syncQueue).get();
      expect(allRows, hasLength(1));
      expect(allRows.first.retryCount, SyncRetryPolicy().maxRetries);
      expect(allRows.first.error, contains('SyncDuplicateMissingError'));
    });

    test('delete error marks row as attempted', () async {
      final mock = MockClient((request) async {
        if (request.method == 'DELETE') {
          return http.Response(
            '{"error": "server error"}',
            500,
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
        entityId: 'vid-err',
        action: 'delete',
      );

      final engine = buildSyncTestEngine(db, mock);
      final result = await engine.processQueue(const SyncOptions());

      expect(result.success, isFalse);
      expect(result.failed, 1);
      final pending = await queue.pendingItems();
      expect(pending, hasLength(1));
      expect(pending.first.retryCount, 1);
    });
  });

  group('SyncEngine._processOne successful upload', () {
    test('audio create uploads and removes queue row', () async {
      final mock = MockClient((request) async {
        if (request.method == 'POST' &&
            request.url.path == '/api/v1/mine/audios') {
          return http.Response(
            jsonEncode({
              'audio': {
                'id': 'aud-ok',
                'aid': 'aid-ok',
                'provider': 'user',
                'title': 'Test',
                'duration': 10,
                'language': 'en',
                'updated_at': '2026-07-01T00:00:00.000Z',
                'created_at': '2026-07-01T00:00:00.000Z',
              },
            }),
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

      final now = DateTime.utc(2026, 1, 1);
      await db.audioDao.insertRow(
        AudioRow(
          id: 'aud-ok',
          aid: 'aid-ok',
          provider: 'user',
          title: 'Test',
          description: null,
          thumbnailUrl: null,
          durationSeconds: 10,
          language: 'en',
          translationKey: null,
          sourceText: null,
          voice: null,
          source: null,
          localUri: null,
          md5: null,
          size: null,
          localMtimeMs: null,
          mediaUrl: null,
          syncStatus: 'pending',
          serverUpdatedAt: null,
          createdAt: now,
          updatedAt: now,
        ),
      );
      await queue.addOrUpsert(
        entityType: 'audio',
        entityId: 'aud-ok',
        action: 'create',
      );

      final engine = buildSyncTestEngine(db, mock);
      final result = await engine.processQueue(const SyncOptions());

      expect(result.success, isTrue);
      expect(result.synced, 1);
      expect(await queue.pendingItems(), isEmpty);
      final updated = await db.audioDao.getById('aud-ok');
      expect(updated!.syncStatus, 'synced');
    });

    test('video create uploads and removes queue row', () async {
      final mock = MockClient((request) async {
        if (request.method == 'POST' &&
            request.url.path == '/api/v1/mine/videos') {
          return http.Response(
            jsonEncode({
              'video': {
                'id': 'vid-ok',
                'vid': 'vid-ok',
                'provider': 'youtube',
                'title': 'Test',
                'duration': 10,
                'language': 'en',
                'updated_at': '2026-07-01T00:00:00.000Z',
                'created_at': '2026-07-01T00:00:00.000Z',
              },
            }),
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

      final now = DateTime.utc(2026, 1, 1);
      await db.videoDao.insertRow(
        VideoRow(
          id: 'vid-ok',
          vid: 'vid-ok',
          provider: 'youtube',
          title: 'Test',
          description: null,
          thumbnailUrl: null,
          durationSeconds: 10,
          language: 'en',
          source: null,
          localUri: null,
          md5: null,
          size: null,
          mediaUrl: null,
          syncStatus: 'pending',
          serverUpdatedAt: null,
          createdAt: now,
          updatedAt: now,
        ),
      );
      await queue.addOrUpsert(
        entityType: 'video',
        entityId: 'vid-ok',
        action: 'create',
      );

      final engine = buildSyncTestEngine(db, mock);
      final result = await engine.processQueue(const SyncOptions());

      expect(result.success, isTrue);
      expect(result.synced, 1);
      expect(await queue.pendingItems(), isEmpty);
      final updated = await db.videoDao.getById('vid-ok');
      expect(updated!.syncStatus, 'synced');
    });

    test('recording create uploads and removes queue row', () async {
      final mock = MockClient((request) async {
        if (request.method == 'POST' &&
            request.url.path == '/api/v1/mine/recordings') {
          return http.Response(
            jsonEncode({
              'recording': {
                'id': 'rec-ok',
                'target_type': 'video',
                'target_id': 'v1',
                'reference_start': 0,
                'reference_duration': 1000,
                'reference_text': 'hello',
                'language': 'en',
                'duration': 2000,
                'updated_at': '2026-07-01T00:00:00.000Z',
                'created_at': '2026-07-01T00:00:00.000Z',
              },
            }),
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

      final now = DateTime.utc(2026, 1, 1);
      await db.recordingDao.insertRow(
        RecordingRow(
          id: 'rec-ok',
          targetType: 'video',
          targetId: 'v1',
          referenceStart: 0,
          referenceDuration: 1000,
          referenceText: 'hello',
          language: 'en',
          duration: 2000,
          md5: null,
          audioUrl: null,
          pronunciationScore: null,
          assessmentJson: null,
          localPath: null,
          syncStatus: 'pending',
          serverUpdatedAt: null,
          createdAt: now,
          updatedAt: now,
        ),
      );
      await queue.addOrUpsert(
        entityType: 'recording',
        entityId: 'rec-ok',
        action: 'create',
      );

      final engine = buildSyncTestEngine(db, mock);
      final result = await engine.processQueue(const SyncOptions());

      expect(result.success, isTrue);
      expect(result.synced, 1);
      expect(await queue.pendingItems(), isEmpty);
    });

    test('vocabulary_item create uploads and removes queue row', () async {
      final mock = MockClient((request) async {
        if (request.method == 'POST' &&
            request.url.path == '/api/v1/mine/vocabulary_items') {
          return http.Response(
            jsonEncode({
              'vocabularyItem': {
                'id': 'vi-ok',
                'word': 'hello',
                'language': 'en',
                'target_language': 'zh',
                'status': 'learning',
                'ease_factor': 2.5,
                'interval': 1,
                'next_review_at': '2026-07-02T00:00:00.000Z',
                'reviews_count': 0,
                'contexts_count': 0,
                'updated_at': '2026-07-01T00:00:00.000Z',
                'created_at': '2026-07-01T00:00:00.000Z',
              },
            }),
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

      final now = DateTime.utc(2026, 1, 1);
      await db.vocabularyItemDao.insertRow(
        VocabularyItemRow(
          id: 'vi-ok',
          word: 'hello',
          language: 'en',
          targetLanguage: 'zh',
          status: 'learning',
          easeFactor: 2.5,
          interval: 1,
          nextReviewAt: DateTime.utc(2026, 7, 2),
          reviewsCount: 0,
          lastReviewedAt: null,
          contextsCount: 0,
          explanation: null,
          syncStatus: 'pending',
          serverUpdatedAt: null,
          createdAt: now,
          updatedAt: now,
        ),
      );
      await queue.addOrUpsert(
        entityType: 'vocabulary_item',
        entityId: 'vi-ok',
        action: 'create',
      );

      final engine = buildSyncTestEngine(db, mock);
      final result = await engine.processQueue(const SyncOptions());

      expect(result.success, isTrue);
      expect(result.synced, 1);
      expect(await queue.pendingItems(), isEmpty);
    });

    test('vocabulary_context create uploads and removes queue row', () async {
      final mock = MockClient((request) async {
        if (request.method == 'POST' &&
            request.url.path == '/api/v1/mine/vocabulary_contexts') {
          return http.Response(
            jsonEncode({
              'vocabularyContext': {
                'id': 'vc-ok',
                'vocabulary_item_id': 'vi-ok',
                'text': 'hello world',
                'source_type': 'video',
                'source_id': 'v1',
                'locator': '{}',
                'updated_at': '2026-07-01T00:00:00.000Z',
                'created_at': '2026-07-01T00:00:00.000Z',
              },
            }),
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

      final now = DateTime.utc(2026, 1, 1);
      await db.vocabularyContextDao.insertRow(
        VocabularyContextRow(
          id: 'vc-ok',
          vocabularyItemId: 'vi-ok',
          contextText: 'hello world',
          sourceType: 'video',
          sourceId: 'v1',
          locatorJson: '{}',
          explanation: null,
          syncStatus: 'pending',
          serverUpdatedAt: null,
          createdAt: now,
          updatedAt: now,
        ),
      );
      await queue.addOrUpsert(
        entityType: 'vocabulary_context',
        entityId: 'vc-ok',
        action: 'create',
      );

      final engine = buildSyncTestEngine(db, mock);
      final result = await engine.processQueue(const SyncOptions());

      expect(result.success, isTrue);
      expect(result.synced, 1);
      expect(await queue.pendingItems(), isEmpty);
    });
  });
}
