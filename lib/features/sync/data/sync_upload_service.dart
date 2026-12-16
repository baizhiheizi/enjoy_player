/// Upload local entities to Enjoy API (metadata only).
library;

import 'package:drift/drift.dart';

import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/data/api/api_exception.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/api/services/audio_api.dart';
import 'package:enjoy_player/data/api/services/craft_entries_api.dart';
import 'package:enjoy_player/data/api/services/recording_api.dart';
import 'package:enjoy_player/data/api/services/video_api.dart';
import 'package:enjoy_player/data/api/services/vocabulary_api.dart';
import 'package:enjoy_player/features/craft/application/craft_audio_cloud_uploader.dart';
import 'package:enjoy_player/features/sync/data/sync_serializers.dart';

final _log = logNamed('sync.upload');

/// Thrown when a server upload response omits the required `updatedAt` field.
///
/// Without `updatedAt` we cannot trust [serverUpdatedAt] — defaulting to
/// `DateTime.now()` would silently make the local row appear newer than the
/// server and trigger spurious re-uploads that could clobber concurrent
/// server-side edits. The row is left untouched and the sync queue will retry.
class SyncMissingUpdatedAtError extends Error {
  SyncMissingUpdatedAtError(this.entity, this.id);

  final String entity;
  final String id;

  @override
  String toString() =>
      'SyncMissingUpdatedAtError($entity $id): server response missing updatedAt';
}

/// Server reported the entity already exists, but GET-by-id returned 404.
///
/// Retries will not recover (create keeps failing as duplicate; fetch keeps
/// 404). The sync engine marks the queue row permanently failed.
class SyncDuplicateMissingError extends Error {
  SyncDuplicateMissingError(this.entity, this.id);

  final String entity;
  final String id;

  @override
  String toString() =>
      'SyncDuplicateMissingError($entity $id): '
      'create said already exists but GET returned 404';
}

/// Uploads local rows to the Enjoy API (metadata only), persisting the
/// server-acked state back into Drift.
///
/// Accepted bypass of the MediaRegistry seam (issue #723): the post-upload
/// persists stamp several sync-only fields (`syncStatus`, `serverUpdatedAt`,
/// server `mediaUrl`) onto a row the caller already holds, per entity type —
/// a registry detour would add nothing over the typed `insertRow` replace.
class SyncUploadService {
  SyncUploadService({
    required this._db,
    required this._audioApi,
    required this._videoApi,
    required this._recordingApi,
    required this._vocabularyApi,
    this._craftAudioCloudUploader,
    this._craftEntriesApi,
  });

  final AppDatabase _db;
  final AudioApi _audioApi;
  final VideoApi _videoApi;
  final RecordingApi _recordingApi;
  final VocabularyApi _vocabularyApi;
  final CraftAudioCloudUploader? _craftAudioCloudUploader;
  final CraftEntriesApi? _craftEntriesApi;

  Future<void> _persistSynced({
    required int? completeQueueRowId,
    required Future<void> Function() write,
  }) async {
    if (completeQueueRowId == null) {
      await write();
      return;
    }
    await _db.transaction(() async {
      await write();
      await _db.syncQueueDao.deleteId(completeQueueRowId);
    });
  }

  Future<void> uploadAudio(AudioRow row, {int? completeQueueRowId}) async {
    String? signedId;
    if (row.provider == 'craft' && _craftAudioCloudUploader != null) {
      signedId = await _craftAudioCloudUploader.uploadIfNeeded(row);
    }

    final inner = await _uploadOrRecover(
      upload: () => _audioApi.uploadAudio(
        prepareForSyncAudioMap(row, signedId: signedId),
      ),
      fetch: () => _audioApi.audio(row.id),
      entity: 'audio',
      id: row.id,
      envelopeKey: 'audio',
    );

    final serverMediaUrl = inner['mediaUrl'] as String? ?? row.mediaUrl;
    if (row.provider == 'craft' &&
        signedId != null &&
        (serverMediaUrl == null || serverMediaUrl.isEmpty)) {
      _log.warning(
        'craft_audio_attach_unsupported media_id=${row.id} '
        'server_returned_no_media_url; row stays pending for retry',
      );
      throw StateError(
        'craft_audio_attach_unsupported media_id=${row.id} '
        'server_returned_no_media_url',
      );
    }

    final serverUpdated = _requireServerUpdated(
      inner,
      entity: 'audio',
      id: row.id,
    );
    await _persistSynced(
      completeQueueRowId: completeQueueRowId,
      write: () async {
        final updated = await _db.audioDao.markSyncedFields(
          row.id,
          serverUpdated,
          extraColumns: {
            if (serverMediaUrl != row.mediaUrl && serverMediaUrl != null)
              'media_url': Variable<String>(serverMediaUrl),
          },
        );
        if (!updated) {
          await _db.audioDao.insertRow(
            row.copyWith(
              syncStatus: const Value('synced'),
              serverUpdatedAt: Value(serverUpdated),
              mediaUrl: Value(serverMediaUrl),
              updatedAt: serverUpdated,
            ),
          );
        }
      },
    );
  }

  Future<void> uploadVideo(VideoRow row, {int? completeQueueRowId}) async {
    final inner = await _uploadVideoPayload(row);
    await _persistSyncedVideo(
      row,
      inner,
      completeQueueRowId: completeQueueRowId,
    );
  }

  Future<Map<String, dynamic>> _uploadVideoPayload(VideoRow row) {
    return _uploadOrRecover(
      upload: () => _videoApi.uploadVideo(prepareForSyncVideoMap(row)),
      fetch: () => _videoApi.video(row.id),
      entity: 'video',
      id: row.id,
      envelopeKey: 'video',
    );
  }

  Future<void> _persistSyncedVideo(
    VideoRow row,
    Map<String, dynamic> inner, {
    int? completeQueueRowId,
  }) async {
    final serverUpdated = _requireServerUpdated(
      inner,
      entity: 'video',
      id: row.id,
    );
    final serverMediaUrl = inner['mediaUrl'] as String? ?? row.mediaUrl;
    await _persistSynced(
      completeQueueRowId: completeQueueRowId,
      write: () async {
        final updated = await _db.videoDao.markSyncedFields(
          row.id,
          serverUpdated,
          extraColumns: {
            if (serverMediaUrl != row.mediaUrl && serverMediaUrl != null)
              'media_url': Variable<String>(serverMediaUrl),
          },
        );
        if (!updated) {
          await _db.videoDao.insertRow(
            row.copyWith(
              syncStatus: const Value('synced'),
              serverUpdatedAt: Value(serverUpdated),
              mediaUrl: Value(serverMediaUrl),
              updatedAt: serverUpdated,
            ),
          );
        }
      },
    );
  }

  Future<void> uploadRecording(
    RecordingRow row, {
    int? completeQueueRowId,
  }) async {
    final inner = await _uploadOrRecover(
      upload: () =>
          _recordingApi.uploadRecording(prepareForSyncRecordingMap(row)),
      fetch: () => _recordingApi.recording(row.id),
      entity: 'recording',
      id: row.id,
      envelopeKey: 'recording',
      recoverFromDuplicate: false,
    );
    final serverUpdated = _requireServerUpdated(
      inner,
      entity: 'recording',
      id: row.id,
    );
    final serverAudioUrl = inner['audioUrl'] as String? ?? row.audioUrl;
    await _persistSynced(
      completeQueueRowId: completeQueueRowId,
      write: () async {
        final updated = await _db.recordingDao.markSyncedFields(
          row.id,
          serverUpdated,
          extraColumns: {
            if (serverAudioUrl != row.audioUrl && serverAudioUrl != null)
              'audio_url': Variable<String>(serverAudioUrl),
          },
        );
        if (!updated) {
          await _db.recordingDao.insertRow(
            row.copyWith(
              syncStatus: const Value('synced'),
              serverUpdatedAt: Value(serverUpdated),
              audioUrl: Value(serverAudioUrl),
              updatedAt: serverUpdated,
            ),
          );
        }
      },
    );
  }

  Future<void> uploadVocabularyItem(
    VocabularyItemRow row, {
    int? completeQueueRowId,
  }) async {
    final inner = await _uploadOrRecover(
      upload: () => _vocabularyApi.uploadVocabularyItem(
        prepareForSyncVocabularyItemMap(row),
      ),
      fetch: () => _vocabularyApi.vocabularyItem(row.id),
      entity: 'vocabulary_item',
      id: row.id,
      envelopeKey: 'vocabularyItem',
      ensureUpdatedAtOnCreate: true,
    );
    final serverUpdated = _requireServerUpdated(
      inner,
      entity: 'vocabulary_item',
      id: row.id,
    );
    await _persistSynced(
      completeQueueRowId: completeQueueRowId,
      write: () async {
        final updated = await _db.vocabularyItemDao.markSyncedFields(
          row.id,
          serverUpdated,
        );
        if (!updated) {
          await _db.vocabularyItemDao.updateRow(
            row.copyWith(
              syncStatus: const Value('synced'),
              serverUpdatedAt: Value(serverUpdated),
              updatedAt: serverUpdated,
            ),
          );
        }
      },
    );
  }

  Future<void> uploadVocabularyContext(
    VocabularyContextRow row, {
    int? completeQueueRowId,
  }) async {
    final inner = await _uploadOrRecover(
      upload: () => _vocabularyApi.uploadVocabularyContext(
        prepareForSyncVocabularyContextMap(row),
      ),
      fetch: () => _vocabularyApi.vocabularyContext(row.id),
      entity: 'vocabulary_context',
      id: row.id,
      envelopeKey: 'vocabularyContext',
      ensureUpdatedAtOnCreate: true,
    );
    final serverUpdated = _requireServerUpdated(
      inner,
      entity: 'vocabulary_context',
      id: row.id,
    );
    await _persistSynced(
      completeQueueRowId: completeQueueRowId,
      write: () async {
        final updated = await _db.vocabularyContextDao.markSyncedFields(
          row.id,
          serverUpdated,
        );
        if (!updated) {
          await _db.vocabularyContextDao.updateRow(
            row.copyWith(
              syncStatus: const Value('synced'),
              serverUpdatedAt: Value(serverUpdated),
              updatedAt: serverUpdated,
            ),
          );
        }
      },
    );
  }

  /// Creates [entity] and recovers the server row when the create reports a
  /// duplicate: refetch by id, and treat a 404 as [SyncDuplicateMissingError].
  ///
  /// [ensureUpdatedAtOnCreate] covers the vocabulary endpoints that may answer
  /// a create with `{ success: true }`; the duplicate refetch never needs it
  /// because the fetched row is the server row itself.
  ///
  /// [recoverFromDuplicate] is `false` for recordings, whose create endpoint
  /// has no by-id refetch policy — the duplicate propagates to the sync engine.
  Future<Map<String, dynamic>> _uploadOrRecover({
    required Future<Map<String, dynamic>> Function() upload,
    required Future<Map<String, dynamic>> Function() fetch,
    required String entity,
    required String id,
    required String envelopeKey,
    bool ensureUpdatedAtOnCreate = false,
    bool recoverFromDuplicate = true,
  }) async {
    try {
      final inner = unwrapEntity(await upload(), envelopeKey);
      if (!ensureUpdatedAtOnCreate) return inner;
      return await _ensureUpdatedAt(
        inner,
        entity: entity,
        id: id,
        fetchById: fetch,
        envelopeKey: envelopeKey,
      );
    } on ApiException catch (e) {
      if (!recoverFromDuplicate || !e.isDuplicateEntity) rethrow;
      _log.fine('$entity $id already on server; fetching existing row');
      try {
        return unwrapEntity(await fetch(), envelopeKey);
      } on ApiException catch (fetchError) {
        if (fetchError.statusCode == 404) {
          throw SyncDuplicateMissingError(entity, id);
        }
        rethrow;
      }
    }
  }

  /// Older mine vocabulary create endpoints returned `{ success: true }`
  /// without the row. Refetch by id so sync can stamp [serverUpdatedAt].
  Future<Map<String, dynamic>> _ensureUpdatedAt(
    Map<String, dynamic> inner, {
    required String entity,
    required String id,
    required Future<Map<String, dynamic>> Function() fetchById,
    required String envelopeKey,
  }) async {
    if (parseIsoDate(inner['updatedAt']) != null) return inner;
    _log.info(
      '$entity $id: upload ok but response missing updatedAt; fetching row',
    );
    final response = await fetchById();
    return unwrapEntity(response, envelopeKey);
  }

  DateTime _requireServerUpdated(
    Map<String, dynamic> inner, {
    required String entity,
    required String id,
  }) {
    final parsed = parseIsoDate(inner['updatedAt']);
    if (parsed == null) {
      _log.warning(
        'server response missing updatedAt for $entity $id; refusing to write',
      );
      throw SyncMissingUpdatedAtError(entity, id);
    }
    return parsed;
  }

  /// Deletes an audio row. For crafted audios (`provider = 'craft'`),
  /// the underlying cloud blob is removed by the server as part of the
  /// row-delete cascade (`has_one_attached :file` with
  /// `dependent: :destroy`). The web app uses the same pattern (verified
  /// during the pre-implementation audit, see ADR-0081 §T001 finding);
  /// the Flutter player therefore sends only the entity id and does not
  /// make a separate blob-delete call.
  Future<void> deleteAudio(String id) =>
      _deleteWith404Guard(() => _audioApi.deleteAudio(id));

  Future<void> deleteVideo(String id) =>
      _deleteWith404Guard(() => _videoApi.deleteVideo(id));

  Future<void> deleteRecording(String id) =>
      _deleteWith404Guard(() => _recordingApi.deleteRecording(id));

  Future<void> deleteVocabularyItem(String id) =>
      _deleteWith404Guard(() => _vocabularyApi.deleteVocabularyItem(id));

  Future<void> deleteVocabularyContext(String id) =>
      _deleteWith404Guard(() => _vocabularyApi.deleteVocabularyContext(id));

  Future<void> uploadCraftEntry(
    CraftEntryRow row, {
    int? completeQueueRowId,
  }) async {
    final api = _craftEntriesApi;
    if (api == null) {
      if (completeQueueRowId != null) {
        await _db.syncQueueDao.deleteId(completeQueueRowId);
      }
      return;
    }
    final inner = await api.update(row.id, prepareForSyncCraftEntryMap(row));
    final serverUpdated = _requireServerUpdated(
      inner,
      entity: 'craft_entry',
      id: row.id,
    );
    await _persistSynced(
      completeQueueRowId: completeQueueRowId,
      write: () => _db.craftEntryDao.markSynced(row.id, serverUpdated),
    );
  }

  Future<void> deleteCraftEntry(String id) async {
    final api = _craftEntriesApi;
    if (api == null) return;
    await _deleteWith404Guard(() => api.delete(id));
  }

  /// Runs a server delete, treating a `404` response as success (the entity
  /// was already gone on the server). Any other [ApiException] is rethrown so
  /// the sync queue can retry or fail the row.
  Future<void> _deleteWith404Guard(Future<void> Function() delete) async {
    try {
      await delete();
    } on ApiException catch (e) {
      if (e.statusCode == 404) return;
      rethrow;
    }
  }
}
