/// Riverpod wiring for [SyncEngine] dependencies.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:enjoy_player/data/api/api_client_provider.dart';
import 'package:enjoy_player/data/api/services/ai/ai_api_providers.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/data/db/settings_keys.dart';
import 'package:enjoy_player/data/api/services/api_providers.dart';
import 'package:enjoy_player/data/api/services/audio_api.dart';
import 'package:enjoy_player/data/api/services/recording_api.dart';
import 'package:enjoy_player/data/api/services/video_api.dart';
import 'package:enjoy_player/data/api/services/vocabulary_api.dart';
import 'package:enjoy_player/data/files/file_storage.dart';
import 'package:enjoy_player/features/craft/application/craft_audio_cloud_uploader.dart';
import 'package:enjoy_player/features/sync/application/queue_for_sync.dart';
import 'package:enjoy_player/features/sync/application/sync_engine.dart';
import 'package:enjoy_player/features/sync/data/recording_target_sync_service.dart';
import 'package:enjoy_player/features/sync/data/sync_download_service.dart';
import 'package:enjoy_player/features/sync/data/sync_queue_repository.dart';
import 'package:enjoy_player/features/sync/data/sync_upload_service.dart';
import 'package:enjoy_player/features/sync/domain/sync_queue_job.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';

part 'sync_providers.g.dart';

@Riverpod(keepAlive: true)
SyncQueueRepository syncQueueRepository(Ref ref) =>
    SyncQueueRepository(ref.watch(appDatabaseProvider));

@Riverpod(keepAlive: true)
Future<String?> syncLastFullSyncAt(Ref ref) => ref
    .watch(appDatabaseProvider)
    .settingsDao
    .readSetting(SettingsKeys.syncLastFullSyncAt);

@Riverpod(keepAlive: true)
Stream<SyncQueueSnapshot> syncQueueSnapshot(Ref ref) =>
    ref.watch(syncQueueRepositoryProvider).watchSnapshot(detailLimit: 50);

@Riverpod(keepAlive: true)
CraftAudioCloudUploader craftAudioCloudUploader(Ref ref) =>
    CraftAudioCloudUploader(
      fileStorage: FileStorage(),
      directUploadsApi: ref.watch(directUploadsApiProvider),
    );

@Riverpod(keepAlive: true)
SyncUploadService syncUploadService(Ref ref) => SyncUploadService(
  db: ref.watch(appDatabaseProvider),
  audioApi: AudioApi(ref.watch(apiClientProvider)),
  videoApi: VideoApi(ref.watch(apiClientProvider)),
  recordingApi: RecordingApi(ref.watch(apiClientProvider)),
  vocabularyApi: VocabularyApi(ref.watch(apiClientProvider)),
  craftAudioCloudUploader: ref.watch(craftAudioCloudUploaderProvider),
  craftEntriesApi: ref.watch(craftEntriesApiProvider),
);

@Riverpod(keepAlive: true)
SyncDownloadService syncDownloadService(Ref ref) => SyncDownloadService(
  db: ref.watch(appDatabaseProvider),
  audioApi: AudioApi(ref.watch(apiClientProvider)),
  videoApi: VideoApi(ref.watch(apiClientProvider)),
  recordingApi: RecordingApi(ref.watch(apiClientProvider)),
  vocabularyApi: VocabularyApi(ref.watch(apiClientProvider)),
  craftEntriesApi: ref.watch(craftEntriesApiProvider),
);

@Riverpod(keepAlive: true)
RecordingTargetSyncService recordingTargetSyncService(Ref ref) =>
    RecordingTargetSyncService(
      db: ref.watch(appDatabaseProvider),
      recordingApi: RecordingApi(ref.watch(apiClientProvider)),
    );

@Riverpod(keepAlive: true)
SyncEngine syncEngine(Ref ref) => SyncEngine(
  db: ref.watch(appDatabaseProvider),
  queue: ref.watch(syncQueueRepositoryProvider),
  upload: ref.watch(syncUploadServiceProvider),
  download: ref.watch(syncDownloadServiceProvider),
  youtubeTranscripts: ref.watch(youtubeTranscriptsClientProvider),
);

@Riverpod(keepAlive: true)
SyncEnqueueFn syncEnqueue(Ref ref) {
  final queue = ref.watch(syncQueueRepositoryProvider);
  final engine = ref.watch(syncEngineProvider);
  return (type, id, action) =>
      enqueuePendingSync(ref, queue, engine, type, id, action);
}

/// Job-shaped entry of the typed enqueue seam (issue #749): persists a
/// pre-built typed [SyncQueueJob] through the shared
/// [SyncQueueRepository.addJob] dedup contract and — when signed in — the
/// same [scheduleSyncQueueDrain] tail as `syncEnqueueProvider` above, so a
/// durable retry starts draining immediately instead of waiting for
/// `SyncCtrl`'s 5-minute timer.
///
/// A manual provider (same "avoids extra codegen" precedent as
/// `cloud_providers.dart`): the generated `syncEnqueueProvider` and every
/// `SyncEnqueueFn` consumer (craft, library, shadow_reading, vocabulary)
/// keep their exact `(type, id, action)` surface.
final syncEnqueueJobProvider = Provider<SyncEnqueueJobFn>((ref) {
  final queue = ref.watch(syncQueueRepositoryProvider);
  final engine = ref.watch(syncEngineProvider);
  return (job) => enqueueSyncJob(ref, queue, engine, job);
});
