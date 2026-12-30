import 'dart:convert';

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
import 'package:enjoy_player/features/sync/domain/sync_retry_policy.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../../fakes/fake_transcripts_api.dart';
import '../../fixtures/test_api_client.dart';

/// Builds a [MockClient] returning empty lists for GET pulls and 200 for
/// DELETE/POST requests.
MockClient permissiveSyncMock() => MockClient((request) async {
  final path = request.url.path;
  if (request.method == 'GET' &&
      (path.contains('/vocabulary_items') ||
          path.contains('/vocabulary_contexts') ||
          path.contains('/audios') ||
          path.contains('/videos') ||
          path.contains('/recordings'))) {
    return http.Response(
      '[]',
      200,
      headers: {'content-type': 'application/json'},
    );
  }
  if (request.method == 'DELETE') {
    return http.Response(
      '{}',
      200,
      headers: {'content-type': 'application/json'},
    );
  }
  if (request.method == 'POST') {
    return http.Response(
      jsonEncode({
        'audio': {'id': 'x', 'updated_at': '2026-01-01T00:00:00.000Z'},
      }),
      200,
      headers: {'content-type': 'application/json'},
    );
  }
  return http.Response('not found', 404);
});

/// Encodes a `youtube_upload` retry queue payload matching issue #717.
String youtubeUploadPayload({
  required String videoId,
  required String language,
  String source = 'official',
  required List<Map<String, dynamic>> timeline,
}) => jsonEncode({
  'kind': 'youtube_upload',
  'videoId': videoId,
  'language': language,
  'source': source,
  'timeline': timeline,
});

/// Builds a [SyncEngine] backed by [db] and [mock] and registers disposal.
SyncEngine buildSyncTestEngine(
  AppDatabase db,
  MockClient mock, {
  YoutubeTranscriptsClient? youtubeTranscripts,
}) {
  final client = createTestApiClient(httpClient: mock, accessToken: 'tok');
  final engine = SyncEngine(
    db: db,
    queue: SyncQueueRepository(db),
    upload: SyncUploadService(
      db: db,
      audioApi: AudioApi(client),
      videoApi: VideoApi(client),
      recordingApi: RecordingApi(client),
      vocabularyApi: VocabularyApi(client),
      youtubeTranscripts: youtubeTranscripts ?? FakeTranscriptsApi(),
    ),
    download: SyncDownloadService(db: db, vocabularyApi: VocabularyApi(client)),
  );
  addTearDown(engine.dispose);
  return engine;
}

/// [SyncQueueRepository] returning a fixed [snapshot] to reproduce stale
/// snapshot races against concurrent queue refreshes.
class StaleSnapshotQueue extends SyncQueueRepository {
  StaleSnapshotQueue(super.db, this.snapshot);

  final List<SyncQueueRow> snapshot;

  @override
  Future<List<SyncQueueRow>> pendingItems({int limit = 500}) async => snapshot;

  @override
  Future<List<SyncQueueRow>> eligibleItems({
    int limit = 500,
    SyncRetryPolicy? policy,
  }) async => snapshot;
}
