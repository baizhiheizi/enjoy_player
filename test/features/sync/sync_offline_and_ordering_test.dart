import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:enjoy_player/data/api/api_client.dart';
import 'package:enjoy_player/data/api/api_exception.dart';
import 'package:enjoy_player/data/api/services/audio_api.dart';
import 'package:enjoy_player/data/api/services/recording_api.dart';
import 'package:enjoy_player/data/api/services/video_api.dart';
import 'package:enjoy_player/data/api/services/vocabulary_api.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/features/sync/application/sync_engine.dart';
import 'package:enjoy_player/features/sync/data/sync_download_service.dart';
import 'package:enjoy_player/features/sync/data/sync_queue_repository.dart';
import 'package:enjoy_player/features/sync/data/sync_upload_service.dart';
import 'package:enjoy_player/features/sync/domain/sync_retry_policy.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

SyncEngine _engine(
  AppDatabase db,
  MockClient mock, {
  SyncRetryPolicy? retryPolicy,
}) {
  final client = ApiClient(
    httpClient: mock,
    getBaseUrl: () async => 'https://enjoy.example.com',
    getAccessToken: () async => ['tok', 'sync'].join('-'),
    maxRetries: 0,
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
}
