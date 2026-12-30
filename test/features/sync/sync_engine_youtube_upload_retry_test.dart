import 'dart:async';
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:enjoy_player/data/api/services/audio_api.dart';
import 'package:enjoy_player/data/api/services/recording_api.dart';
import 'package:enjoy_player/data/api/services/video_api.dart';
import 'package:enjoy_player/data/api/services/vocabulary_api.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/features/sync/application/sync_engine.dart';
import 'package:enjoy_player/features/sync/data/sync_download_service.dart';
import 'package:enjoy_player/features/sync/data/sync_queue_repository.dart';
import 'package:enjoy_player/features/sync/data/sync_upload_service.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fakes/fake_transcripts_api.dart';
import '../../fixtures/test_api_client.dart';
import '_sync_engine_test_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SyncEngine youtube_upload retry rows (issue #717)', () {
    test(
      'drain re-uploads payload timeline and clears row on success',
      () async {
        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        final queue = SyncQueueRepository(db);
        final api = FakeTranscriptsApi();

        await queue.addOrUpsert(
          entityType: 'video',
          entityId: 'dQw4w9WgXcQ/en',
          action: 'update',
          payloadJson: youtubeUploadPayload(
            videoId: 'dQw4w9WgXcQ',
            language: 'en',
            timeline: const [
              {'text': 'hello', 'start': 0, 'duration': 1000},
              {'text': 'world', 'start': 1000, 'duration': 1500},
            ],
          ),
        );

        final engine = buildSyncTestEngine(
          db,
          permissiveSyncMock(),
          youtubeTranscripts: api,
        );
        final result = await engine.processQueue(const SyncOptions());

        expect(result.success, isTrue);
        expect(result.synced, 1);
        expect(api.uploads, hasLength(1));
        expect(api.uploads.single.videoId, 'dQw4w9WgXcQ');
        expect(api.uploads.single.language, 'en');
        expect(api.uploads.single.source, 'official');
        expect(api.uploads.single.timeline, [
          {'text': 'hello', 'start': 0, 'duration': 1000},
          {'text': 'world', 'start': 1000, 'duration': 1500},
        ]);
        expect(await db.videoDao.getById('dQw4w9WgXcQ/en'), isNull);
        expect(await queue.pendingItems(), isEmpty);
        expect(await db.select(db.syncQueue).get(), isEmpty);
      },
    );

    test(
      'failed retry marks row attempted (retryCount++), not removed',
      () async {
        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        final queue = SyncQueueRepository(db);
        final api = FakeTranscriptsApi(uploadShouldFail: true);

        await queue.addOrUpsert(
          entityType: 'video',
          entityId: 'dQw4w9WgXcQ/en',
          action: 'update',
          payloadJson: youtubeUploadPayload(
            videoId: 'dQw4w9WgXcQ',
            language: 'en',
            timeline: const [
              {'text': 'hello', 'start': 0, 'duration': 1000},
            ],
          ),
        );

        final engine = buildSyncTestEngine(
          db,
          permissiveSyncMock(),
          youtubeTranscripts: api,
        );
        final result = await engine.processQueue(const SyncOptions());

        expect(result.success, isFalse);
        expect(result.failed, 1);
        expect(api.uploads, hasLength(1));
        final pending = await queue.pendingItems();
        expect(pending, hasLength(1));
        expect(pending.first.retryCount, 1);
        expect(pending.first.error, isNotNull);
      },
    );

    test(
      'duplicate enqueue of same videoId/language keeps one row, latest wins',
      () async {
        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        final queue = SyncQueueRepository(db);
        final api = FakeTranscriptsApi();

        for (final text in ['stale', 'fresh']) {
          await queue.addOrUpsert(
            entityType: 'video',
            entityId: 'dQw4w9WgXcQ/en',
            action: 'update',
            payloadJson: youtubeUploadPayload(
              videoId: 'dQw4w9WgXcQ',
              language: 'en',
              timeline: [
                {'text': text, 'start': 0, 'duration': 1000},
              ],
            ),
          );
        }
        expect(await db.select(db.syncQueue).get(), hasLength(1));

        final engine = buildSyncTestEngine(
          db,
          permissiveSyncMock(),
          youtubeTranscripts: api,
        );
        await engine.processQueue(const SyncOptions());

        expect(api.uploads, hasLength(1));
        expect(api.uploads.single.timeline.single['text'], 'fresh');
        expect(await db.select(db.syncQueue).get(), isEmpty);
      },
    );

    test(
      'malformed youtube_upload payload is dropped, never crashes drain',
      () async {
        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        final queue = SyncQueueRepository(db);
        final api = FakeTranscriptsApi();

        await queue.addOrUpsert(
          entityType: 'video',
          entityId: 'broken/en',
          action: 'update',
          payloadJson: jsonEncode({'kind': 'youtube_upload'}),
        );

        final engine = buildSyncTestEngine(
          db,
          permissiveSyncMock(),
          youtubeTranscripts: api,
        );
        final result = await engine.processQueue(const SyncOptions());

        expect(result.success, isTrue);
        expect(result.synced, 1);
        expect(api.uploads, isEmpty);
        expect(await db.select(db.syncQueue).get(), isEmpty);
      },
    );

    test('payload-less video update rows still take the drop path', () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final queue = SyncQueueRepository(db);
      final api = FakeTranscriptsApi();

      await queue.addOrUpsert(
        entityType: 'video',
        entityId: 'missing-video',
        action: 'update',
      );

      final engine = buildSyncTestEngine(
        db,
        permissiveSyncMock(),
        youtubeTranscripts: api,
      );
      final result = await engine.processQueue(const SyncOptions());

      expect(result.success, isTrue);
      expect(result.synced, 1);
      expect(api.uploads, isEmpty);
      expect(await queue.pendingItems(), isEmpty);
    });

    test('F1: timeline entry that is not a Map drops the whole payload '
        '(no partial upload)', () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final queue = SyncQueueRepository(db);
      final api = FakeTranscriptsApi();

      await queue.addOrUpsert(
        entityType: 'video',
        entityId: 'dQw4w9WgXcQ/en',
        action: 'update',
        payloadJson: jsonEncode({
          'kind': 'youtube_upload',
          'videoId': 'dQw4w9WgXcQ',
          'language': 'en',
          'source': 'official',
          'timeline': [
            {'text': 'hello', 'start': 0, 'duration': 1000},
            7,
          ],
        }),
      );

      final engine = buildSyncTestEngine(
        db,
        permissiveSyncMock(),
        youtubeTranscripts: api,
      );
      final result = await engine.processQueue(const SyncOptions());

      expect(result.success, isTrue);
      expect(result.synced, 1);
      expect(api.uploads, isEmpty, reason: 'malformed payload → no upload');
      expect(
        await db.select(db.syncQueue).get(),
        isEmpty,
        reason: 'malformed payload row is dropped',
      );
    });

    test('drop path keeps a row refreshed between snapshot and remove '
        '(F3 guard applies to undecodable rows)', () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final queue = SyncQueueRepository(db);
      final api = FakeTranscriptsApi();

      const videoId = 'dQw4w9WgXcQ';
      const language = 'en';
      final stalePayload = jsonEncode({'kind': 'youtube_upload'});
      final freshPayload = youtubeUploadPayload(
        videoId: videoId,
        language: language,
        timeline: [
          {'text': 'fresh', 'start': 0, 'duration': 1000},
        ],
      );

      await queue.addOrUpsert(
        entityType: 'video',
        entityId: '$videoId/$language',
        action: 'update',
        payloadJson: stalePayload,
      );

      final staleSnapshot = await queue.pendingItems();
      await queue.addOrUpsert(
        entityType: 'video',
        entityId: '$videoId/$language',
        action: 'update',
        payloadJson: freshPayload,
      );

      final client = createTestApiClient(
        httpClient: permissiveSyncMock(),
        accessToken: 'tok',
      );
      final engine = SyncEngine(
        db: db,
        queue: StaleSnapshotQueue(db, staleSnapshot),
        upload: SyncUploadService(
          db: db,
          audioApi: AudioApi(client),
          videoApi: VideoApi(client),
          recordingApi: RecordingApi(client),
          vocabularyApi: VocabularyApi(client),
          youtubeTranscripts: api,
        ),
        download: SyncDownloadService(
          db: db,
          vocabularyApi: VocabularyApi(client),
        ),
      );
      addTearDown(engine.dispose);

      final result = await engine.processQueue(const SyncOptions());

      expect(result.success, isTrue);
      expect(api.uploads, isEmpty);
      final afterDrop = await db.select(db.syncQueue).get();
      expect(afterDrop, hasLength(1));
      expect(
        afterDrop.single.payloadJson,
        freshPayload,
        reason: 'refreshed payload must survive the undecodable snapshot',
      );

      final freshEngine = buildSyncTestEngine(
        db,
        permissiveSyncMock(),
        youtubeTranscripts: api,
      );
      await freshEngine.processQueue(const SyncOptions());
      expect(await db.select(db.syncQueue).get(), isEmpty);
      expect(api.uploads, hasLength(1));
      expect(api.uploads.single.timeline.single['text'], 'fresh');
    });

    test('F3: successful upload does not delete a refreshed payload '
        '(refresh-during-upload race)', () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final queue = SyncQueueRepository(db);

      const videoId = 'dQw4w9WgXcQ';
      const language = 'en';
      final stalePayload = youtubeUploadPayload(
        videoId: videoId,
        language: language,
        timeline: [
          {'text': 'stale', 'start': 0, 'duration': 1000},
        ],
      );
      final freshPayload = youtubeUploadPayload(
        videoId: videoId,
        language: language,
        timeline: [
          {'text': 'fresh', 'start': 0, 'duration': 1000},
        ],
      );

      await queue.addOrUpsert(
        entityType: 'video',
        entityId: '$videoId/$language',
        action: 'update',
        payloadJson: stalePayload,
      );

      final uploadStarted = Completer<void>();
      final releaseUpload = Completer<void>();
      final api = FakeTranscriptsApi(
        onUpload: () async {
          if (!uploadStarted.isCompleted) uploadStarted.complete();
          await releaseUpload.future;
          return true;
        },
      );

      final engine = buildSyncTestEngine(
        db,
        permissiveSyncMock(),
        youtubeTranscripts: api,
      );

      final drainFuture = engine.processQueue(const SyncOptions());
      await uploadStarted.future;

      await queue.addOrUpsert(
        entityType: 'video',
        entityId: '$videoId/$language',
        action: 'update',
        payloadJson: freshPayload,
      );

      final beforeRelease = await db.select(db.syncQueue).get();
      expect(beforeRelease, hasLength(1));
      expect(beforeRelease.single.payloadJson, freshPayload);

      releaseUpload.complete();
      final result = await drainFuture;

      expect(result.success, isTrue);
      expect(api.uploads, hasLength(1));
      expect(api.uploads.single.timeline.single['text'], 'stale');
      final after = await db.select(db.syncQueue).get();
      expect(after, hasLength(1));
      expect(
        after.single.payloadJson,
        freshPayload,
        reason: 'refreshed payload must survive the older upload success',
      );

      await engine.processQueue(const SyncOptions());
      expect(await db.select(db.syncQueue).get(), isEmpty);
      expect(api.uploads, hasLength(2));
      expect(api.uploads.last.timeline.single['text'], 'fresh');
    });
  });
}
