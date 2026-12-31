/// Upload local entities to Enjoy API (metadata only).
library;

import 'package:drift/drift.dart';

import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/data/api/api_exception.dart';
import 'package:enjoy_player/data/api/services/ai/youtube_transcripts_api.dart';
import 'package:enjoy_player/data/api/services/audio_api.dart';
import 'package:enjoy_player/data/api/services/craft_entries_api.dart';
import 'package:enjoy_player/data/api/services/recording_api.dart';
import 'package:enjoy_player/data/api/services/video_api.dart';
import 'package:enjoy_player/data/api/services/vocabulary_api.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/bulk_pk_rows_mixin.dart';
import 'package:enjoy_player/features/sync/data/sync_serializers.dart';
import 'package:enjoy_player/features/sync/domain/sync_errors.dart';
import 'package:enjoy_player/features/sync/domain/sync_queue_job.dart';

export 'package:enjoy_player/features/sync/domain/sync_errors.dart';

final _log = logNamed('sync.upload');

/// Narrow uploader contract so sync does not depend on the `craft` feature.
abstract interface class CraftAudioBlobUploader {
  Future<String?> uploadIfNeeded(AudioRow row);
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
    this._youtubeTranscripts,
  });

  final AppDatabase _db;
  final AudioApi _audioApi;
  final VideoApi _videoApi;
  final RecordingApi _recordingApi;
  final VocabularyApi _vocabularyApi;
  final CraftAudioBlobUploader? _craftAudioCloudUploader;
  final CraftEntriesApi? _craftEntriesApi;
  final YoutubeTranscriptsClient? _youtubeTranscripts;

  Future<void> _persistSynced({
    required Future<bool> Function()? beforeAck,
    required Future<void> Function() write,
  }) async {
    if (beforeAck == null) {
      await write();
      return;
    }
    await _db.transaction(() async {
      if (!await beforeAck()) return;
      await write();
    });
  }

  /// Creates [entity], recovers duplicate rows via [fetch] (treating 404 as
  /// [SyncDuplicateMissingError]), validates the payload, and marks [dao]
  /// synced.
  ///
  /// [ensureUpdatedAtOnCreate] covers vocabulary endpoints that may answer a
  /// create with `{ success: true }`. [recoverFromDuplicate] is `false` for
  /// recordings, whose duplicate error propagates to the sync engine.
  Future<void> _uploadAndMarkSynced<R extends Insertable<R>>({
    required Future<Map<String, dynamic>> Function() upload,
    required Future<Map<String, dynamic>> Function() fetch,
    required String entity,
    required String id,
    required BulkPkRowsMixin<AppDatabase, R> dao,
    required DateTime expectedUpdatedAt,
    String? envelopeKey,
    Future<bool> Function()? beforeAck,
    void Function(Map<String, dynamic> inner)? validateResponse,
    (String column, String jsonKey, String? localValue)? syncUrl,
    bool ensureUpdatedAtOnCreate = false,
    bool recoverFromDuplicate = true,
  }) async {
    final key = envelopeKey ?? entity;
    Map<String, dynamic> inner;
    try {
      final created = unwrapEntity(await upload(), key);
      if (!ensureUpdatedAtOnCreate ||
          parseIsoDate(created['updatedAt']) != null) {
        inner = created;
      } else {
        _log.info(
          '$entity $id: upload ok but response missing updatedAt; fetching row',
        );
        inner = unwrapEntity(await fetch(), key);
      }
    } on ApiException catch (e) {
      if (!recoverFromDuplicate || !e.isDuplicateEntity) rethrow;
      _log.fine('$entity $id already on server; fetching existing row');
      try {
        inner = unwrapEntity(await fetch(), key);
      } on ApiException catch (fetchError) {
        if (fetchError.statusCode == 404) {
          throw SyncDuplicateMissingError(entity, id);
        }
        rethrow;
      }
    }
    validateResponse?.call(inner);
    final serverUpdated = _requireServerUpdated(inner, entity: entity, id: id);
    final serverUrl = syncUrl == null ? null : inner[syncUrl.$2] as String?;
    await _persistSynced(
      beforeAck: beforeAck,
      write: () => dao.markSyncedFields(
        id,
        serverUpdated,
        expectedUpdatedAt: expectedUpdatedAt,
        extraColumns: <String, Expression>{
          if (syncUrl != null && serverUrl != null && serverUrl != syncUrl.$3)
            syncUrl.$1: Variable<String>(serverUrl),
        },
      ),
    );
  }

  Future<void> uploadAudio(
    AudioRow row, {
    Future<bool> Function()? beforeAck,
  }) async {
    String? signedId;
    if (row.provider == 'craft' && _craftAudioCloudUploader != null) {
      signedId = await _craftAudioCloudUploader.uploadIfNeeded(row);
    }

    await _uploadAndMarkSynced(
      upload: () => _audioApi.uploadAudio(
        prepareForSyncAudioMap(row, signedId: signedId),
      ),
      fetch: () => _audioApi.audio(row.id),
      entity: 'audio',
      id: row.id,
      dao: _db.audioDao,
      expectedUpdatedAt: row.updatedAt,
      beforeAck: beforeAck,
      validateResponse: (inner) {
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
      },
      syncUrl: ('media_url', 'mediaUrl', row.mediaUrl),
    );
  }

  Future<void> uploadVideo(
    VideoRow row, {
    Future<bool> Function()? beforeAck,
  }) => _uploadAndMarkSynced(
    upload: () => _videoApi.uploadVideo(prepareForSyncVideoMap(row)),
    fetch: () => _videoApi.video(row.id),
    entity: 'video',
    id: row.id,
    dao: _db.videoDao,
    expectedUpdatedAt: row.updatedAt,
    beforeAck: beforeAck,
    syncUrl: ('media_url', 'mediaUrl', row.mediaUrl),
  );

  Future<void> uploadRecording(
    RecordingRow row, {
    Future<bool> Function()? beforeAck,
  }) => _uploadAndMarkSynced(
    upload: () =>
        _recordingApi.uploadRecording(prepareForSyncRecordingMap(row)),
    fetch: () => _recordingApi.recording(row.id),
    entity: 'recording',
    id: row.id,
    dao: _db.recordingDao,
    expectedUpdatedAt: row.updatedAt,
    recoverFromDuplicate: false,
    beforeAck: beforeAck,
    syncUrl: ('audio_url', 'audioUrl', row.audioUrl),
  );

  Future<void> uploadVocabularyItem(
    VocabularyItemRow row, {
    Future<bool> Function()? beforeAck,
  }) async => _uploadAndMarkSynced(
    upload: () async => _vocabularyApi.uploadVocabularyItem(
      await prepareForSyncVocabularyItemMapAsync(row),
    ),
    fetch: () => _vocabularyApi.vocabularyItem(row.id),
    entity: 'vocabulary_item',
    id: row.id,
    envelopeKey: 'vocabularyItem',
    dao: _db.vocabularyItemDao,
    expectedUpdatedAt: row.updatedAt,
    ensureUpdatedAtOnCreate: true,
    beforeAck: beforeAck,
  );

  Future<void> uploadVocabularyContext(
    VocabularyContextRow row, {
    Future<bool> Function()? beforeAck,
  }) async => _uploadAndMarkSynced(
    upload: () async => _vocabularyApi.uploadVocabularyContext(
      await prepareForSyncVocabularyContextMapAsync(row),
    ),
    fetch: () => _vocabularyApi.vocabularyContext(row.id),
    entity: 'vocabulary_context',
    id: row.id,
    envelopeKey: 'vocabularyContext',
    dao: _db.vocabularyContextDao,
    expectedUpdatedAt: row.updatedAt,
    ensureUpdatedAtOnCreate: true,
    beforeAck: beforeAck,
  );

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
    Future<bool> Function()? beforeAck,
  }) async {
    final api = _craftEntriesApi;
    if (api == null) {
      if (beforeAck != null) {
        await beforeAck();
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
      beforeAck: beforeAck,
      write: () => _db.craftEntryDao.markSyncedFields(
        row.id,
        serverUpdated,
        expectedUpdatedAt: row.updatedAt,
        extraWhere: _db.craftEntries.deletedAt.isNull(),
      ),
    );
  }

  Future<void> uploadYoutubeTranscriptRetry(
    SyncYoutubeUploadRetry retry, {
    Future<bool> Function()? beforeAck,
  }) async {
    final client = _youtubeTranscripts;
    if (client == null) {
      throw StateError(
        'youtube_upload retry for ${retry.videoId}/${retry.language} '
        'has no YoutubeTranscriptsClient configured',
      );
    }
    final ok = await client.uploadTranscript(
      videoId: retry.videoId,
      language: retry.language,
      source: retry.source,
      timeline: retry.timeline,
    );
    if (!ok) {
      throw StateError(
        'youtube_upload retry for ${retry.videoId}/${retry.language} returned '
        'false (worker rejected or transport failure)',
      );
    }
    if (beforeAck != null) {
      await beforeAck();
    }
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
