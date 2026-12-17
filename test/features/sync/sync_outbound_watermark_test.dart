import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:enjoy_player/data/api/api_client.dart';
import 'package:enjoy_player/data/api/services/ai/youtube_transcripts_api.dart';
import 'package:enjoy_player/data/api/services/audio_api.dart';
import 'package:enjoy_player/data/api/services/craft_entries_api.dart';
import 'package:enjoy_player/data/api/services/recording_api.dart';
import 'package:enjoy_player/data/api/services/video_api.dart';
import 'package:enjoy_player/data/api/services/vocabulary_api.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/features/sync/application/sync_engine.dart';
import 'package:enjoy_player/features/sync/data/sync_download_service.dart';
import 'package:enjoy_player/features/sync/data/sync_queue_repository.dart';
import 'package:enjoy_player/features/sync/data/sync_upload_service.dart';
import 'package:enjoy_player/features/sync/domain/sync_queue_job.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _FakeCraftEntriesApi extends CraftEntriesApi {
  _FakeCraftEntriesApi(super.client, {this.onUpdate});

  final Future<void> Function()? onUpdate;

  @override
  Future<Map<String, dynamic>> update(
    String id,
    Map<String, dynamic> craftEntry,
  ) async {
    if (onUpdate != null) await onUpdate!();
    return {'id': id, 'updatedAt': '2026-12-08T10:00:00.000Z'};
  }
}

class _FakeTranscriptsClient implements YoutubeTranscriptsClient {
  _FakeTranscriptsClient({this.uploadResult = true});

  bool uploadResult;
  int uploadCalls = 0;

  @override
  Future<List<Map<String, dynamic>>> fetchClientProfiles() async => const [];

  @override
  Future<Map<String, dynamic>?> getCachedTranscript({
    required String videoId,
    required String language,
  }) async => null;

  @override
  Future<List<Map<String, dynamic>>> listCachedTranscripts({
    required String videoId,
  }) async => const [];

  @override
  Future<bool> uploadTranscript({
    required String videoId,
    required String language,
    required String source,
    required List<Map<String, dynamic>> timeline,
    Map<String, dynamic>? metadata,
  }) async {
    uploadCalls++;
    return uploadResult;
  }
}

ApiClient _client(MockClient mock) => ApiClient(
  httpClient: mock,
  getBaseUrl: () async => 'https://enjoy.example.com',
  getAccessToken: () async => 'tok',
);

final _baseTime = DateTime.utc(2026, 7, 1, 12, 0, 0);

AudioRow _audioRow(String id, {String title = 'Original'}) => AudioRow(
  id: id,
  aid: id,
  provider: 'user',
  title: title,
  description: null,
  thumbnailUrl: null,
  durationSeconds: 30,
  language: 'en',
  translationKey: null,
  sourceText: null,
  voice: null,
  source: null,
  localUri: null,
  localMtimeMs: null,
  md5: null,
  size: null,
  mediaUrl: null,
  syncStatus: 'pending',
  serverUpdatedAt: null,
  createdAt: _baseTime,
  updatedAt: _baseTime,
);

VideoRow _videoRow(String id) => VideoRow(
  id: id,
  vid: 'dQw4w9WgXcQ',
  provider: 'youtube',
  title: 'Video',
  description: null,
  thumbnailUrl: null,
  durationSeconds: 60,
  language: 'en',
  source: 'youtube',
  localUri: null,
  md5: null,
  size: null,
  mediaUrl: null,
  syncStatus: 'pending',
  serverUpdatedAt: null,
  createdAt: _baseTime,
  updatedAt: _baseTime,
);

RecordingRow _recordingRow(String id) => RecordingRow(
  id: id,
  targetType: 'Audio',
  targetId: 'aud-1',
  referenceStart: 0,
  referenceDuration: 1000,
  referenceText: 'hello',
  language: 'en',
  duration: 800,
  md5: null,
  audioUrl: null,
  pronunciationScore: null,
  assessmentJson: null,
  localPath: null,
  syncStatus: 'pending',
  serverUpdatedAt: null,
  createdAt: _baseTime,
  updatedAt: _baseTime,
);

VocabularyItemRow _vocabItemRow(String id) => VocabularyItemRow(
  id: id,
  word: 'hello',
  language: 'en',
  targetLanguage: 'zh',
  status: 'new',
  easeFactor: 2.5,
  interval: 0,
  nextReviewAt: _baseTime,
  reviewsCount: 0,
  lastReviewedAt: null,
  contextsCount: 1,
  explanation: null,
  syncStatus: 'pending',
  serverUpdatedAt: null,
  createdAt: _baseTime,
  updatedAt: _baseTime,
);

VocabularyContextRow _vocabContextRow(String id) => VocabularyContextRow(
  id: id,
  vocabularyItemId: 'vi-1',
  contextText: 'hello world',
  sourceType: 'Video',
  sourceId: 'vid-1',
  locatorJson: '{"start":0,"duration":1}',
  explanation: null,
  syncStatus: 'pending',
  serverUpdatedAt: null,
  createdAt: _baseTime,
  updatedAt: _baseTime,
);

CraftEntryRow _craftEntryRow(String id) => CraftEntryRow(
  id: id,
  inputKind: 'text',
  inputMode: 'native_or_mixed',
  sourceText: 'hello',
  targetLanguage: 'en-US',
  naturalText: 'Hello.',
  conciseText: '',
  formalText: '',
  activeVariant: 'natural',
  highlightsJson: '[]',
  audioVariantsJson: '{}',
  practiceCount: 0,
  contextRefJson: '{}',
  syncStatus: 'pending',
  createdAt: _baseTime,
  updatedAt: _baseTime,
);

void main() {
  group('SyncQueueDao monotonic watermark', () {
    test(
      'same-second conflict advances createdAt by 1 and preserves retry state',
      () async {
        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        final queue = SyncQueueRepository(db);

        final first = await db.syncQueueDao.upsertQueueRow(
          entityType: 'audio',
          entityId: 'a1',
          action: 'update',
          payloadJson: '{"v":1}',
          createdAt: _baseTime,
        );
        await queue.markAttempted(first.id, error: 'transient');

        final second = await db.syncQueueDao.upsertQueueRow(
          entityType: 'audio',
          entityId: 'a1',
          action: 'update',
          payloadJson: '{"v":2}',
          createdAt: _baseTime,
        );

        expect(second.id, first.id);
        expect(second.payloadJson, '{"v":2}');
        expect(
          second.createdAt.toUtc(),
          _baseTime.add(const Duration(seconds: 1)),
        );
        expect(second.retryCount, 1);
        expect(second.error, 'transient');

        expect(await queue.removeByIdIfWatermark(first.id, _baseTime), isFalse);
        expect(await queue.pendingItems(), hasLength(1));

        expect(
          await queue.removeByIdIfWatermark(second.id, second.createdAt),
          isTrue,
        );
        expect(await queue.pendingItems(), isEmpty);
      },
    );
  });

  group('In-flight edit watermark guard', () {
    test(
      'same-second edit during upload preserves pending status and queue row',
      () async {
        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        final queue = SyncQueueRepository(db);
        await db.audioDao.insertRow(_audioRow('aud-race'));

        final initialRow = await db.syncQueueDao.upsertQueueRow(
          entityType: 'audio',
          entityId: 'aud-race',
          action: 'update',
          createdAt: _baseTime,
        );

        final uploadStarted = Completer<void>();
        final releaseUpload = Completer<void>();
        final uploadedTitles = <String>[];
        final mock = MockClient((req) async {
          if (req.method == 'POST' && req.url.path == '/api/v1/mine/audios') {
            final body = jsonDecode(req.body) as Map<String, dynamic>;
            final audio = body['audio'] as Map<String, dynamic>;
            uploadedTitles.add(audio['title'] as String);
            if (!uploadStarted.isCompleted) {
              uploadStarted.complete();
              await releaseUpload.future;
            }
            return http.Response(
              jsonEncode({
                'audio': {
                  'id': 'aud-race',
                  'updatedAt': '2026-07-02T00:00:00.000Z',
                },
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('unexpected', 500);
        });

        final client = _client(mock);
        final engine = SyncEngine(
          db: db,
          queue: queue,
          upload: SyncUploadService(
            db: db,
            audioApi: AudioApi(client),
            videoApi: VideoApi(client),
            recordingApi: RecordingApi(client),
            vocabularyApi: VocabularyApi(client),
          ),
          download: SyncDownloadService(
            db: db,
            audioApi: AudioApi(client),
            videoApi: VideoApi(client),
            recordingApi: RecordingApi(client),
            vocabularyApi: VocabularyApi(client),
          ),
        );

        final firstDrain = engine.processQueue(const SyncOptions());
        await uploadStarted.future;

        await db.audioDao.insertRow(
          _audioRow(
            'aud-race',
            title: 'Edited',
          ).copyWith(syncStatus: const Value('pending'), updatedAt: _baseTime),
        );
        final refreshedQueue = await db.syncQueueDao.upsertQueueRow(
          entityType: 'audio',
          entityId: 'aud-race',
          action: 'update',
          createdAt: initialRow.createdAt,
        );
        expect(refreshedQueue.createdAt.isAfter(initialRow.createdAt), isTrue);

        releaseUpload.complete();
        await firstDrain;

        final afterFirst = await db.audioDao.getById('aud-race');
        expect(afterFirst!.title, 'Edited');
        expect(afterFirst.syncStatus, 'pending');
        expect(await queue.pendingItems(), hasLength(1));

        final secondDrain = await engine.processQueue(const SyncOptions());
        expect(secondDrain.success, isTrue);
        expect(uploadedTitles, ['Original', 'Edited']);

        final afterSecond = await db.audioDao.getById('aud-race');
        expect(afterSecond!.syncStatus, 'synced');
        expect(await queue.pendingItems(), isEmpty);
      },
    );
  });

  group('Deleted-in-flight non-resurrection', () {
    test(
      'deleting local entities while upload is in flight does not resurrect them',
      () async {
        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);

        await db.audioDao.insertRow(_audioRow('aud-del'));
        await db.videoDao.insertRow(_videoRow('vid-del'));
        await db.recordingDao.insertRow(_recordingRow('rec-del'));
        await db.vocabularyItemDao.insertRow(_vocabItemRow('vi-del'));
        await db.vocabularyContextDao.insertRow(_vocabContextRow('vc-del'));

        final mock = MockClient((req) async {
          final path = req.url.path;
          if (path == '/api/v1/mine/audios') {
            await db.audioDao.deleteId('aud-del');
            return http.Response(
              jsonEncode({
                'audio': {
                  'id': 'aud-del',
                  'updatedAt': '2026-07-02T00:00:00.000Z',
                },
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (path == '/api/v1/mine/videos') {
            await db.videoDao.deleteId('vid-del');
            return http.Response(
              jsonEncode({
                'video': {
                  'id': 'vid-del',
                  'updatedAt': '2026-07-02T00:00:00.000Z',
                },
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (path == '/api/v1/mine/recordings') {
            await db.recordingDao.deleteId('rec-del');
            return http.Response(
              jsonEncode({
                'recording': {
                  'id': 'rec-del',
                  'updatedAt': '2026-07-02T00:00:00.000Z',
                },
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (path == '/api/v1/mine/vocabulary_items') {
            await db.vocabularyItemDao.deleteById('vi-del');
            return http.Response(
              jsonEncode({
                'vocabularyItem': {
                  'id': 'vi-del',
                  'updatedAt': '2026-07-02T00:00:00.000Z',
                },
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (path == '/api/v1/mine/vocabulary_contexts') {
            await db.vocabularyContextDao.deleteManyByIds(['vc-del']);
            return http.Response(
              jsonEncode({
                'vocabularyContext': {
                  'id': 'vc-del',
                  'updatedAt': '2026-07-02T00:00:00.000Z',
                },
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('unexpected', 500);
        });

        final client = _client(mock);
        final upload = SyncUploadService(
          db: db,
          audioApi: AudioApi(client),
          videoApi: VideoApi(client),
          recordingApi: RecordingApi(client),
          vocabularyApi: VocabularyApi(client),
        );

        await upload.uploadAudio(_audioRow('aud-del'));
        await upload.uploadVideo(_videoRow('vid-del'));
        await upload.uploadRecording(_recordingRow('rec-del'));
        await upload.uploadVocabularyItem(_vocabItemRow('vi-del'));
        await upload.uploadVocabularyContext(_vocabContextRow('vc-del'));

        expect(await db.audioDao.getById('aud-del'), isNull);
        expect(await db.videoDao.getById('vid-del'), isNull);
        expect(await db.recordingDao.getById('rec-del'), isNull);
        expect(await db.vocabularyItemDao.getById('vi-del'), isNull);
        expect(await db.vocabularyContextDao.getById('vc-del'), isNull);
      },
    );
  });

  group('Tombstoned CraftEntry non-ack', () {
    test(
      'uploadCraftEntry does not mark a tombstoned CraftEntry synced',
      () async {
        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        final row = _craftEntryRow('ce-tomb');
        await db.craftEntryDao.insertRow(row);

        final client = _client(
          MockClient((_) async => http.Response('{}', 200)),
        );
        final craftApi = _FakeCraftEntriesApi(
          client,
          onUpdate: () => db.craftEntryDao.markTombstone(
            'ce-tomb',
            deletedAt: _baseTime.add(const Duration(seconds: 5)),
          ),
        );
        final upload = SyncUploadService(
          db: db,
          audioApi: AudioApi(client),
          videoApi: VideoApi(client),
          recordingApi: RecordingApi(client),
          vocabularyApi: VocabularyApi(client),
          craftEntriesApi: craftApi,
        );

        await upload.uploadCraftEntry(row);

        final saved = await db.craftEntryDao.getById('ce-tomb');
        expect(saved, isNotNull);
        expect(saved!.deletedAt, isNotNull);
        expect(saved.syncStatus, 'pending');
        expect(saved.serverUpdatedAt, isNull);
      },
    );
  });

  group('SyncUploadService.uploadYoutubeTranscriptRetry', () {
    const retry = SyncYoutubeUploadRetry(
      videoId: 'dQw4w9WgXcQ',
      language: 'en',
      source: 'official',
      timeline: [
        {'text': 'hello', 'start': 0, 'duration': 1000},
      ],
    );

    SyncUploadService buildUpload(
      AppDatabase db, {
      YoutubeTranscriptsClient? transcripts,
    }) {
      final client = _client(MockClient((_) async => http.Response('{}', 200)));
      return SyncUploadService(
        db: db,
        audioApi: AudioApi(client),
        videoApi: VideoApi(client),
        recordingApi: RecordingApi(client),
        vocabularyApi: VocabularyApi(client),
        youtubeTranscripts: transcripts,
      );
    }

    test('calls beforeAck after upload succeeds', () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final transcripts = _FakeTranscriptsClient(uploadResult: true);
      final upload = buildUpload(db, transcripts: transcripts);
      var acked = false;

      await upload.uploadYoutubeTranscriptRetry(
        retry,
        beforeAck: () async {
          acked = true;
          return true;
        },
      );

      expect(transcripts.uploadCalls, 1);
      expect(acked, isTrue);
    });

    test(
      'throws StateError and skips beforeAck when upload returns false',
      () async {
        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        final transcripts = _FakeTranscriptsClient(uploadResult: false);
        final upload = buildUpload(db, transcripts: transcripts);
        var acked = false;

        await expectLater(
          upload.uploadYoutubeTranscriptRetry(
            retry,
            beforeAck: () async {
              acked = true;
              return true;
            },
          ),
          throwsA(isA<StateError>()),
        );
        expect(acked, isFalse);
      },
    );

    test(
      'throws StateError when YoutubeTranscriptsClient is missing',
      () async {
        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        final upload = buildUpload(db);

        await expectLater(
          upload.uploadYoutubeTranscriptRetry(retry),
          throwsA(isA<StateError>()),
        );
      },
    );
  });
}
