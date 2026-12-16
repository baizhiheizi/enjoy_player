import 'dart:convert';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Variable;
import 'package:drift/native.dart';
import 'package:enjoy_player/data/api/api_client.dart';
import 'package:enjoy_player/data/api/services/ai/youtube_transcripts_api.dart';
import 'package:enjoy_player/data/api/services/audio_api.dart';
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

void main() {
  test(
    'SyncEngine + SyncUploadService markSyncedFields preserves blobs and clears queue',
    () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final now = DateTime.utc(2026, 6, 1);
      final bookmark = Uint8List.fromList([10, 20, 30, 40]);

      await db.videoDao.insertRow(
        VideoRow(
          id: 'vid-blob',
          vid: 'vid-blob',
          provider: 'user',
          title: 'Local Video',
          description: 'large-description-blob',
          thumbnailUrl: null,
          durationSeconds: 45,
          language: 'en',
          source: null,
          localUri: 'file:///video.mp4',
          bookmarkData: bookmark,
          md5: 'abc',
          size: 123,
          localMtimeMs: 999,
          mediaUrl: null,
          syncStatus: 'pending',
          serverUpdatedAt: null,
          createdAt: now,
          updatedAt: now,
        ),
      );
      await db.recordingDao.insertRow(
        RecordingRow(
          id: 'rec-blob',
          targetType: 'Video',
          targetId: 'vid-blob',
          referenceStart: 0,
          referenceDuration: 1000,
          referenceText: 'hello',
          language: 'en',
          duration: 800,
          md5: 'rec-md5',
          audioUrl: null,
          pronunciationScore: 92,
          assessmentJson: '{"words":[{"word":"hello"}]}',
          localPath: '/tmp/rec.wav',
          syncStatus: 'pending',
          serverUpdatedAt: null,
          createdAt: now,
          updatedAt: now,
        ),
      );

      final beforeVideoRowid =
          (await db
                  .customSelect(
                    'SELECT rowid FROM videos WHERE id = ?',
                    variables: [Variable.withString('vid-blob')],
                  )
                  .getSingle())
              .read<int>('rowid');

      final queue = SyncQueueRepository(db);
      await queue.addJob(
        const SyncVideoUpsert(id: 'vid-blob', action: SyncAction.create),
      );
      await queue.addJob(
        const SyncRecordingUpsert(id: 'rec-blob', action: SyncAction.create),
      );

      final mock = MockClient((req) async {
        if (req.url.path == '/api/v1/mine/videos') {
          return http.Response(
            jsonEncode({
              'video': {
                'id': 'vid-blob',
                'updated_at': '2026-06-02T00:00:00.000Z',
              },
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (req.url.path == '/api/v1/mine/recordings') {
          return http.Response(
            jsonEncode({
              'recording': {
                'id': 'rec-blob',
                'audio_url': 'https://cdn.example/rec.wav',
                'updated_at': '2026-06-02T00:00:00.000Z',
              },
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('not found', 404);
      });

      final client = ApiClient(
        httpClient: mock,
        getBaseUrl: () async => 'https://enjoy.example.com',
        getAccessToken: () async => 'tok',
      );
      final upload = SyncUploadService(
        db: db,
        audioApi: AudioApi(client),
        videoApi: VideoApi(client),
        recordingApi: RecordingApi(client),
        vocabularyApi: VocabularyApi(client),
      );
      final download = SyncDownloadService(
        db: db,
        audioApi: AudioApi(client),
        videoApi: VideoApi(client),
        recordingApi: RecordingApi(client),
        vocabularyApi: VocabularyApi(client),
      );
      final engine = SyncEngine(
        db: db,
        queue: queue,
        upload: upload,
        download: download,
        youtubeTranscripts: YoutubeTranscriptsApi(client),
      );

      final result = await engine.processQueue(const SyncOptions());
      expect(result.success, isTrue);
      expect(result.synced, 2);
      expect(await queue.pendingItems(), isEmpty);

      final afterVideoRowid =
          (await db
                  .customSelect(
                    'SELECT rowid FROM videos WHERE id = ?',
                    variables: [Variable.withString('vid-blob')],
                  )
                  .getSingle())
              .read<int>('rowid');
      expect(afterVideoRowid, beforeVideoRowid);

      final savedVideo = await db.videoDao.getById('vid-blob');
      expect(savedVideo?.syncStatus, 'synced');
      expect(savedVideo?.description, 'large-description-blob');
      expect(savedVideo?.bookmarkData, bookmark);
      expect(savedVideo?.serverUpdatedAt?.toUtc(), DateTime.utc(2026, 6, 2));

      final savedRec = await db.recordingDao.getById('rec-blob');
      expect(savedRec?.syncStatus, 'synced');
      expect(savedRec?.audioUrl, 'https://cdn.example/rec.wav');
      expect(savedRec?.assessmentJson, '{"words":[{"word":"hello"}]}');
      expect(savedRec?.localPath, '/tmp/rec.wav');
    },
  );
}
