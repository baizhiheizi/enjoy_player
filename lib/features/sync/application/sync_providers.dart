/// Riverpod wiring for [SyncEngine] dependencies.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:enjoy_player/data/api/api_client.dart';
import 'package:enjoy_player/data/api/api_client_provider.dart';
import 'package:enjoy_player/data/api/services/ai/youtube_transcripts_api.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/data/db/settings_keys.dart';
import 'package:enjoy_player/data/api/services/audio_api.dart';
import 'package:enjoy_player/data/api/services/craft_entries_api.dart';
import 'package:enjoy_player/data/api/services/recording_api.dart';
import 'package:enjoy_player/data/api/services/video_api.dart';
import 'package:enjoy_player/data/api/services/vocabulary_api.dart';
import 'package:enjoy_player/features/auth/application/account_session_provider.dart';
import 'package:enjoy_player/features/sync/application/queue_for_sync.dart';
import 'package:enjoy_player/features/sync/application/sync_engine.dart';
import 'package:enjoy_player/features/sync/data/recording_target_sync_service.dart';
import 'package:enjoy_player/features/sync/data/sync_download_service.dart';
import 'package:enjoy_player/features/sync/data/sync_queue_repository.dart';
import 'package:enjoy_player/features/sync/data/sync_upload_service.dart';
import 'package:enjoy_player/features/sync/domain/sync_queue_job.dart';
import 'package:enjoy_player/features/sync/domain/sync_queue_snapshot.dart';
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
    ref.watch(syncQueueRepositoryProvider).watchDomainSnapshot(detailLimit: 50);

/// Factory creating a [CraftAudioBlobUploader] bound to sync's scoped client.
///
/// Wired in `app_composition_overrides.dart` so `sync` does not import `craft`.
final craftAudioBlobUploaderFactoryProvider =
    Provider<CraftAudioBlobUploader Function(ApiClient client)?>((ref) => null);

@Riverpod(keepAlive: true)
CraftAudioBlobUploader? craftAudioCloudUploader(Ref ref) {
  final factory = ref.watch(craftAudioBlobUploaderFactoryProvider);
  if (factory == null) return null;
  return factory(ref.watch(_syncApiClientProvider));
}

/// Session-scoped cancel token aborted when the account changes or sync disposes.
final _syncCancelTokenProvider = Provider<HttpCancelToken>((ref) {
  ref.watch(accountSessionCtrlProvider.select((s) => s.epoch));
  final token = HttpCancelToken();
  ref.onDispose(token.cancel);
  return token;
});

/// Session-scoped [ApiClient] sharing the pooled [httpClientProvider] so
/// disposing sync or switching accounts immediately aborts in-flight requests.
final _syncApiClientProvider = Provider<ApiClient>((ref) {
  final cancelToken = ref.watch(_syncCancelTokenProvider);
  return createScopedApiClient(ref, cancelToken: cancelToken);
});

/// Session-scoped AI worker [ApiClient] bound to the same cancel token.
final _syncAiApiClientProvider = Provider<ApiClient>((ref) {
  final cancelToken = ref.watch(_syncCancelTokenProvider);
  return createScopedApiClient(
    ref,
    cancelToken: cancelToken,
    getBaseUrl: () => ref.read(aiApiBaseUrlProvider.future),
  );
});

@Riverpod(keepAlive: true)
SyncUploadService syncUploadService(Ref ref) {
  final client = ref.watch(_syncApiClientProvider);
  final aiClient = ref.watch(_syncAiApiClientProvider);
  return SyncUploadService(
    db: ref.watch(appDatabaseProvider),
    audioApi: AudioApi(client),
    videoApi: VideoApi(client),
    recordingApi: RecordingApi(client),
    vocabularyApi: VocabularyApi(client),
    craftAudioCloudUploader: ref.watch(craftAudioCloudUploaderProvider),
    craftEntriesApi: CraftEntriesApi(client),
    youtubeTranscripts: YoutubeTranscriptsApi(aiClient),
  );
}

@Riverpod(keepAlive: true)
SyncDownloadService syncDownloadService(Ref ref) {
  final client = ref.watch(_syncApiClientProvider);
  return SyncDownloadService(
    db: ref.watch(appDatabaseProvider),
    vocabularyApi: VocabularyApi(client),
    craftEntriesApi: CraftEntriesApi(client),
  );
}

@Riverpod(keepAlive: true)
RecordingTargetSyncService recordingTargetSyncService(Ref ref) =>
    RecordingTargetSyncService(
      db: ref.watch(appDatabaseProvider),
      recordingApi: RecordingApi(ref.watch(apiClientProvider)),
    );

@Riverpod(keepAlive: true)
SyncEngine syncEngine(Ref ref) {
  final cancelToken = ref.watch(_syncCancelTokenProvider);
  final engine = SyncEngine(
    db: ref.watch(appDatabaseProvider),
    queue: ref.watch(syncQueueRepositoryProvider),
    upload: ref.watch(syncUploadServiceProvider),
    download: ref.watch(syncDownloadServiceProvider),
    getSessionGeneration: () => ref.read(accountSessionCtrlProvider).epoch,
    onCancelInFlight: cancelToken.cancel,
  );
  ref.onDispose(engine.dispose);
  return engine;
}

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
