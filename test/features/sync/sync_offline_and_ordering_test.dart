import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:enjoy_player/data/api/api_client.dart';
import 'package:enjoy_player/data/api/api_exception.dart';
import 'package:enjoy_player/data/api/services/audio_api.dart';
import 'package:enjoy_player/data/api/services/direct_uploads_api.dart';
import 'package:enjoy_player/data/api/services/recording_api.dart';
import 'package:enjoy_player/data/api/services/video_api.dart';
import 'package:enjoy_player/data/api/services/vocabulary_api.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/files/file_storage.dart';
import 'package:enjoy_player/features/craft/data/craft_audio_cloud_uploader.dart';
import 'package:enjoy_player/features/sync/application/sync_engine.dart';
import 'package:enjoy_player/features/sync/data/sync_download_service.dart';
import 'package:enjoy_player/features/sync/data/sync_queue_repository.dart';
import 'package:enjoy_player/features/sync/data/sync_upload_service.dart';
import 'package:enjoy_player/features/sync/domain/sync_retry_policy.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:logging/logging.dart';

SyncEngine _engine(
  AppDatabase db,
  MockClient mock, {
  SyncRetryPolicy? retryPolicy,
  int Function()? getSessionGeneration,
  HttpCancelToken? cancelToken,
}) {
  final client = ApiClient(
    httpClient: mock,
    getBaseUrl: () async => 'https://enjoy.example.com',
    getAccessToken: () async => ['tok', 'sync'].join('-'),
    maxRetries: 0,
    defaultCancelToken: cancelToken,
  );
  return SyncEngine(
    db: db,
    queue: SyncQueueRepository(db, retryPolicy: retryPolicy),
    upload: SyncUploadService(
      db: db,
      audioApi: AudioApi(client),
      videoApi: VideoApi(client),
      recordingApi: RecordingApi(client),
      vocabularyApi: VocabularyApi(client),
    ),
    download: SyncDownloadService(db: db, vocabularyApi: VocabularyApi(client)),
    retryPolicy: retryPolicy,
    getSessionGeneration: getSessionGeneration,
    onCancelInFlight: cancelToken?.cancel,
  );
}

void main() {
  group('classifySyncError', () {
    test('classifies offline, transient, and permanent errors', () {
      expect(
        classifySyncError(const SocketException('offline')),
        SyncFailureKind.offline,
      );
      expect(
        classifySyncError(TimeoutException('timed out')),
        SyncFailureKind.offline,
      );
      expect(
        classifySyncError(http.ClientException('reset')),
        SyncFailureKind.offline,
      );
      expect(
        classifySyncError(const ApiException(message: 'auth', statusCode: 401)),
        SyncFailureKind.offline,
      );
      expect(
        classifySyncError(
          const ApiException(message: 'timeout', statusCode: 408),
        ),
        SyncFailureKind.transient,
      );
      expect(
        classifySyncError(const ApiException(message: 'rate', statusCode: 429)),
        SyncFailureKind.transient,
      );
      expect(
        classifySyncError(const ApiException(message: 'boom', statusCode: 503)),
        SyncFailureKind.transient,
      );
      expect(
        classifySyncError(const ApiException(message: 'bad', statusCode: 422)),
        SyncFailureKind.permanent,
      );
      expect(
        classifySyncError(SyncDuplicateMissingError('video', 'v1')),
        SyncFailureKind.permanent,
      );
    });
  });

  group('SyncEngine offline pause, 4xx permanent fail, and retry timer', () {
    test(
      'offline SocketException pauses drain without incrementing retryCount',
      () async {
        var calls = 0;
        final mock = MockClient((_) async {
          calls++;
          throw const SocketException('no route');
        });
        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        final queue = SyncQueueRepository(db);
        final engine = _engine(db, mock);
        addTearDown(engine.dispose);

        for (var i = 0; i < 6; i++) {
          await queue.addOrUpsert(
            entityType: 'video',
            entityId: 'v-off-$i',
            action: 'delete',
          );
        }

        final result = await engine.fullSync(const SyncOptions());
        expect(result.success, isFalse);
        // Up to 4 workers may already be in flight; remaining items pause.
        expect(calls, inInclusiveRange(1, 4));

        final rows = await db.select(db.syncQueue).get();
        expect(rows, hasLength(6));
        expect(rows.every((r) => r.retryCount == 0), isTrue);
      },
    );

    test(
      'deterministic 422 marks row permanently failed immediately',
      () async {
        final mock = MockClient((_) async {
          return http.Response(jsonEncode({'error': 'invalid'}), 422);
        });
        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        final queue = SyncQueueRepository(db);
        final policy = SyncRetryPolicy(maxRetries: 5);
        final engine = _engine(db, mock, retryPolicy: policy);
        addTearDown(engine.dispose);

        final id = await queue.addOrUpsert(
          entityType: 'video',
          entityId: 'v-422',
          action: 'delete',
        );

        final result = await engine.processQueue(const SyncOptions());
        expect(result.success, isFalse);
        expect(result.failed, 1);

        final row = await (db.select(
          db.syncQueue,
        )..where((t) => t.id.equals(id))).getSingle();
        expect(row.retryCount, policy.maxRetries);
      },
    );

    test(
      'jittered backoff schedules a single delayed timer to retry automatically',
      () async {
        var attempts = 0;
        final secondDone = Completer<void>();
        final mock = MockClient((_) async {
          attempts++;
          if (attempts == 1) {
            return http.Response('{}', 503);
          }
          if (!secondDone.isCompleted) secondDone.complete();
          return http.Response('{}', 200);
        });

        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        // baseDelayMs=600 yields retryCount=1 delay in [1200ms, 1500ms], above
        // Drift's 1-second epoch truncation so the delayed timer always schedules.
        final policy = SyncRetryPolicy(baseDelayMs: 600, jitterRatio: 0.25);
        final queue = SyncQueueRepository(db, retryPolicy: policy);
        final engine = _engine(db, mock, retryPolicy: policy);
        addTearDown(engine.dispose);

        await queue.addOrUpsert(
          entityType: 'video',
          entityId: 'v-timer',
          action: 'delete',
        );

        final first = await engine.processQueue(const SyncOptions());
        expect(first.failed, 1);
        expect(attempts, 1);

        await secondDone.future.timeout(const Duration(seconds: 4));
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(attempts, 2);
        expect(await queue.pendingItems(), isEmpty);
      },
    );

    test('fullSync runs push strictly before inbound pulls', () async {
      final sequence = <String>[];
      final mock = MockClient((request) async {
        sequence.add('${request.method} ${request.url.path}');
        if (request.method == 'DELETE') {
          await Future<void>.delayed(const Duration(milliseconds: 25));
          return http.Response('{}', 200);
        }
        return http.Response('[]', 200);
      });

      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final queue = SyncQueueRepository(db);
      final engine = _engine(db, mock);
      addTearDown(engine.dispose);

      await queue.addOrUpsert(
        entityType: 'video',
        entityId: 'v-order',
        action: 'delete',
      );

      final result = await engine.fullSync(const SyncOptions());
      expect(result.success, isTrue);
      expect(sequence.first, 'DELETE /api/v1/mine/videos/v-order');
      expect(sequence.indexWhere((e) => e.startsWith('GET ')), greaterThan(0));
    });
  });

  group('SyncRetryPolicy jitter', () {
    test(
      'jitteredBackoffDelayMs is deterministic and stays in [base, base*(1+jitter)]',
      () {
        final policy = SyncRetryPolicy(baseDelayMs: 1000, jitterRatio: 0.25);
        final d1 = policy.jitteredBackoffDelayMs(retryCount: 1, seed: 42);
        final d2 = policy.jitteredBackoffDelayMs(retryCount: 1, seed: 42);
        expect(d1, d2);
        expect(d1, inInclusiveRange(2000, 2500));
      },
    );
  });

  group('SyncEngine review regressions', () {
    test(
      'switching accounts while a worker is blocked cancels drain and skips remaining items',
      () async {
        final started = Completer<void>();
        final release = Completer<void>();
        final dispatched = <String>[];
        final cancelToken = HttpCancelToken();
        var sessionEpoch = 1;

        final mock = MockClient((request) async {
          dispatched.add('${request.method} ${request.url.path}');
          if (!started.isCompleted) started.complete();
          await release.future;
          return http.Response('{}', 200);
        });

        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        final queue = SyncQueueRepository(db);
        final engine = _engine(
          db,
          mock,
          getSessionGeneration: () => sessionEpoch,
          cancelToken: cancelToken,
        );
        addTearDown(engine.dispose);

        await queue.addOrUpsert(
          entityType: 'video',
          entityId: 'v-same',
          action: 'delete',
        );
        await queue.addOrUpsert(
          entityType: 'video',
          entityId: 'v-same',
          action: 'update',
        );

        final drain = engine.processQueue(const SyncOptions());
        await started.future;

        sessionEpoch = 2;
        engine.dispose();
        release.complete();

        final result = await drain;
        expect(result.success, isFalse);
        expect(cancelToken.isCancelled, isTrue);
        expect(dispatched, ['DELETE /api/v1/mine/videos/v-same']);
        expect(await db.select(db.syncQueue).get(), hasLength(2));
      },
    );

    test(
      'failed DELETE blocks successor CREATE across backoff until DELETE succeeds',
      () async {
        final sequence = <String>[];
        var deleteAttempts = 0;
        var now = DateTime.utc(2030, 1, 1, 0, 0, 0);
        final policy = SyncRetryPolicy(
          now: () => now,
          baseDelayMs: 5000,
          maxRetries: 5,
        );

        final mock = MockClient((request) async {
          sequence.add('${request.method} ${request.url.path}');
          if (request.method == 'DELETE') {
            deleteAttempts++;
            if (deleteAttempts == 1) {
              return http.Response('{}', 503);
            }
            return http.Response('{}', 200);
          }
          if (request.method == 'POST' &&
              request.url.path == '/api/v1/mine/videos') {
            return http.Response(
              jsonEncode({
                'video': {
                  'id': 'v-ord',
                  'vid': 'hash-1',
                  'provider': 'user',
                  'title': 'Replacement',
                  'duration': 1,
                  'language': 'en',
                  'updated_at': '2030-01-01T00:00:10.000Z',
                  'created_at': '2030-01-01T00:00:10.000Z',
                },
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('unexpected', 500);
        });

        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        final queue = SyncQueueRepository(db, retryPolicy: policy);
        final engine = _engine(db, mock, retryPolicy: policy);
        addTearDown(engine.dispose);

        await db.videoDao.insertRow(
          VideoRow(
            id: 'v-ord',
            vid: 'hash-1',
            provider: 'user',
            title: 'Replacement',
            description: null,
            thumbnailUrl: null,
            durationSeconds: 1,
            language: 'en',
            source: null,
            localUri: 'file:///x.mp4',
            md5: 'hash-1',
            size: 10,
            mediaUrl: null,
            syncStatus: 'pending',
            serverUpdatedAt: null,
            createdAt: now,
            updatedAt: now,
          ),
        );
        final deleteId = await queue.addOrUpsert(
          entityType: 'video',
          entityId: 'v-ord',
          action: 'delete',
        );
        await queue.addOrUpsert(
          entityType: 'video',
          entityId: 'v-ord',
          action: 'create',
          payloadJson: '{}',
        );

        final first = await engine.processQueue(const SyncOptions());
        expect(first.success, isFalse);
        expect(sequence, ['DELETE /api/v1/mine/videos/v-ord']);

        // Pin lastAttempt inside the active backoff window.
        await (db.update(
          db.syncQueue,
        )..where((t) => t.id.equals(deleteId))).write(
          SyncQueueCompanion(
            retryCount: const Value(1),
            lastAttempt: Value(now),
          ),
        );
        expect(await queue.eligibleItems(policy: policy), isEmpty);

        // Advance past backoff: DELETE retries first, then CREATE follows.
        now = now.add(const Duration(seconds: 20));
        final second = await engine.processQueue(const SyncOptions());
        expect(second.success, isTrue);
        expect(sequence, [
          'DELETE /api/v1/mine/videos/v-ord',
          'DELETE /api/v1/mine/videos/v-ord',
          'POST /api/v1/mine/videos',
        ]);
        expect(await db.select(db.syncQueue).get(), isEmpty);
      },
    );

    test(
      'stale 422 response does not permanently fail a newer edit that advanced watermark',
      () async {
        final started = Completer<void>();
        final release = Completer<void>();
        final mock = MockClient((_) async {
          if (!started.isCompleted) started.complete();
          await release.future;
          return http.Response(jsonEncode({'error': 'bad'}), 422);
        });

        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        final queue = SyncQueueRepository(db);
        final engine = _engine(db, mock);
        addTearDown(engine.dispose);

        final now = DateTime.utc(2026, 7, 1);
        await db.videoDao.insertRow(
          VideoRow(
            id: 'v-wm',
            vid: 'hash-wm',
            provider: 'user',
            title: 'v1',
            description: null,
            thumbnailUrl: null,
            durationSeconds: 1,
            language: 'en',
            source: null,
            localUri: 'file:///x.mp4',
            md5: 'hash-wm',
            size: 10,
            mediaUrl: null,
            syncStatus: 'pending',
            serverUpdatedAt: null,
            createdAt: now,
            updatedAt: now,
          ),
        );
        final id = await queue.addOrUpsert(
          entityType: 'video',
          entityId: 'v-wm',
          action: 'create',
          payloadJson: '{"v":1}',
        );

        final drain = engine.processQueue(const SyncOptions());
        await started.future;

        // Concurrent edit advances created_at watermark while POST is in flight.
        await queue.addOrUpsert(
          entityType: 'video',
          entityId: 'v-wm',
          action: 'create',
          payloadJson: '{"v":2}',
        );

        release.complete();
        await drain;

        final row = await (db.select(
          db.syncQueue,
        )..where((t) => t.id.equals(id))).getSingle();
        expect(row.payloadJson, '{"v":2}');
        expect(row.retryCount, 0);
        expect(row.error, isNull);
        expect(row.lastAttempt, isNull);
      },
    );

    test(
      'Craft upload cancelled during local file read never reads new token or sends POST/PUT',
      () async {
        final readStarted = Completer<void>();
        final releaseRead = Completer<void>();
        final storage = _BlockingFileStorage(
          onRead: () async {
            if (!readStarted.isCompleted) readStarted.complete();
            await releaseRead.future;
            return Uint8List.fromList([1, 2, 3, 4]);
          },
        );
        final cancelToken = HttpCancelToken();
        var tokenReads = 0;
        final requests = <String>[];
        final mock = MockClient((request) async {
          requests.add('${request.method} ${request.url.path}');
          return http.Response('{}', 200);
        });
        final client = ApiClient(
          httpClient: mock,
          getBaseUrl: () async => 'https://enjoy.example.com',
          getAccessToken: () async {
            tokenReads++;
            return ['tok', 'acct-b'].join('-');
          },
          defaultCancelToken: cancelToken,
        );
        final uploader = CraftAudioCloudUploader(
          fileStorage: storage,
          directUploadsApi: DirectUploadsApi(client),
        );
        final now = DateTime.utc(2026, 7, 1);
        final audio = AudioRow(
          id: 'craft-a',
          aid: 'aid-a',
          provider: 'craft',
          title: 'Craft A',
          description: null,
          thumbnailUrl: null,
          durationSeconds: 1,
          language: 'en',
          translationKey: null,
          sourceText: null,
          voice: null,
          source: null,
          localUri: 'craft/a.mp3',
          md5: 'abcd1234',
          size: 4,
          localMtimeMs: null,
          mediaUrl: null,
          syncStatus: 'pending',
          serverUpdatedAt: null,
          createdAt: now,
          updatedAt: now,
        );

        final uploadFuture = uploader.uploadIfNeeded(audio);
        await readStarted.future;
        cancelToken.cancel();
        releaseRead.complete();

        await expectLater(
          uploadFuture,
          throwsA(isA<http.RequestAbortedException>()),
        );
        expect(tokenReads, 0);
        expect(requests, isEmpty);
      },
    );

    test(
      'exhausted DELETE still blocks reimport until resetFailed drains DELETE first',
      () async {
        final sequence = <String>[];
        var remoteExists = true;
        final mock = MockClient((request) async {
          sequence.add('${request.method} ${request.url.path}');
          if (request.method == 'DELETE') {
            remoteExists = false;
            return http.Response('{}', 200);
          }
          if (request.method == 'POST' &&
              request.url.path == '/api/v1/mine/videos') {
            remoteExists = true;
            return http.Response(
              jsonEncode({
                'video': {
                  'id': 'v-exhaust',
                  'vid': 'hash-e',
                  'provider': 'user',
                  'title': 'Replacement',
                  'duration': 1,
                  'language': 'en',
                  'updated_at': '2030-01-01T00:00:10.000Z',
                  'created_at': '2030-01-01T00:00:10.000Z',
                },
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('unexpected', 500);
        });

        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        final policy = SyncRetryPolicy(maxRetries: 2, baseDelayMs: 5000);
        final queue = SyncQueueRepository(db, retryPolicy: policy);
        final engine = _engine(db, mock, retryPolicy: policy);
        addTearDown(engine.dispose);

        final now = DateTime.utc(2030, 1, 1);
        await db.videoDao.insertRow(
          VideoRow(
            id: 'v-exhaust',
            vid: 'hash-e',
            provider: 'user',
            title: 'Replacement',
            description: null,
            thumbnailUrl: null,
            durationSeconds: 1,
            language: 'en',
            source: null,
            localUri: 'file:///x.mp4',
            md5: 'hash-e',
            size: 10,
            mediaUrl: null,
            syncStatus: 'pending',
            serverUpdatedAt: null,
            createdAt: now,
            updatedAt: now,
          ),
        );
        final delId = await queue.addOrUpsert(
          entityType: 'video',
          entityId: 'v-exhaust',
          action: 'delete',
        );
        await queue.markPermanentlyFailed(delId, error: 'exhausted');
        await queue.addOrUpsert(
          entityType: 'video',
          entityId: 'v-exhaust',
          action: 'create',
          payloadJson: '{}',
        );

        final blockedResult = await engine.processQueue(const SyncOptions());
        expect(blockedResult.success, isTrue);
        expect(blockedResult.synced, 0);
        expect(sequence, isEmpty);
        expect(await queue.eligibleItems(policy: policy), isEmpty);

        final resetResult = await engine.processQueue(
          const SyncOptions(resetFailed: true),
        );
        expect(resetResult.success, isTrue);
        expect(resetResult.synced, 2);
        expect(sequence, [
          'DELETE /api/v1/mine/videos/v-exhaust',
          'POST /api/v1/mine/videos',
        ]);
        expect(remoteExists, isTrue);
        expect(await db.select(db.syncQueue).get(), isEmpty);
      },
    );

    test(
      'Craft queue upload ClientException redacts signed query params from api and sync logs and preserves retry budget',
      () async {
        final queryValue = ['signed', 'craft', 'redact', 'value'].join('-');
        final signedUrl = Uri.parse(
          'https://storage.example.com/upload/craft-blob?X-Amz-Signature=$queryValue',
        );
        final mock = MockClient((request) async {
          if (request.method == 'POST' &&
              request.url.path == '/api/v1/direct_uploads') {
            return http.Response(
              jsonEncode({
                'signedId': 'signed-blob-1',
                'directUpload': {
                  'url': signedUrl.toString(),
                  'headers': {'Content-Type': 'audio/mpeg'},
                },
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (request.method == 'PUT' &&
              request.url.host == 'storage.example.com') {
            throw http.ClientException('upload reset', signedUrl);
          }
          return http.Response('unexpected', 500);
        });

        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        final queue = SyncQueueRepository(db);
        final client = ApiClient(
          httpClient: mock,
          getBaseUrl: () async => 'https://enjoy.example.com',
          getAccessToken: () async => ['tok', 'sync'].join('-'),
          maxRetries: 0,
        );
        final uploader = CraftAudioCloudUploader(
          fileStorage: _BlockingFileStorage(
            onRead: () async => Uint8List.fromList([1, 2, 3, 4]),
          ),
          directUploadsApi: DirectUploadsApi(client),
        );
        final engine = SyncEngine(
          db: db,
          queue: queue,
          upload: SyncUploadService(
            db: db,
            audioApi: AudioApi(client),
            videoApi: VideoApi(client),
            recordingApi: RecordingApi(client),
            vocabularyApi: VocabularyApi(client),
            craftAudioCloudUploader: uploader,
          ),
          download: SyncDownloadService(
            db: db,
            vocabularyApi: VocabularyApi(client),
          ),
        );
        addTearDown(engine.dispose);

        final now = DateTime.utc(2026, 7, 1);
        await db.audioDao.insertRow(
          AudioRow(
            id: 'craft-log',
            aid: 'aid-log',
            provider: 'craft',
            title: 'Craft Log',
            description: null,
            thumbnailUrl: null,
            durationSeconds: 1,
            language: 'en',
            translationKey: null,
            sourceText: null,
            voice: null,
            source: null,
            localUri: 'craft/log.mp3',
            md5: 'abcd1234',
            size: 4,
            localMtimeMs: null,
            mediaUrl: null,
            syncStatus: 'pending',
            serverUpdatedAt: null,
            createdAt: now,
            updatedAt: now,
          ),
        );
        final id = await queue.addOrUpsert(
          entityType: 'audio',
          entityId: 'craft-log',
          action: 'create',
        );

        final apiRecords = <LogRecord>[];
        final syncRecords = <LogRecord>[];
        final apiSub = Logger('api').onRecord.listen(apiRecords.add);
        final syncSub = Logger('sync').onRecord.listen(syncRecords.add);
        addTearDown(apiSub.cancel);
        addTearDown(syncSub.cancel);

        final result = await engine.processQueue(const SyncOptions());
        expect(result.success, isFalse);

        final row = await (db.select(
          db.syncQueue,
        )..where((t) => t.id.equals(id))).getSingle();
        expect(row.retryCount, 0);

        expect(apiRecords, isNotEmpty);
        expect(syncRecords, isNotEmpty);
        for (final record in [...apiRecords, ...syncRecords]) {
          expect(record.message, isNot(contains(queryValue)));
          expect(record.error?.toString() ?? '', isNot(contains(queryValue)));
        }
      },
    );
  });
}

final class _BlockingFileStorage extends FileStorage {
  _BlockingFileStorage({required this.onRead});

  final Future<Uint8List?> Function() onRead;

  @override
  Future<Uint8List?> readAppManagedMedia(String? fileUri) => onRead();
}
