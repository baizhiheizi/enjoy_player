import 'dart:math' as math;

import 'package:enjoy_player/core/application/in_flight_op.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/data/api/services/ai/youtube_transcripts_api.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/media_registry.dart';
import 'package:enjoy_player/features/sync/data/sync_download_service.dart';
import 'package:enjoy_player/features/sync/data/sync_queue_repository.dart';
import 'package:enjoy_player/features/sync/data/sync_upload_service.dart';
import 'package:enjoy_player/features/sync/domain/sync_queue_job.dart';
import 'package:enjoy_player/features/sync/domain/sync_retry_policy.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';

final _log = logNamed('sync');

/// Prefer deletes before creates/updates for the same entity so a
/// delete-then-reimport cannot race cloud DELETE with POST.
int syncActionProcessOrder(String action) => switch (action) {
  'delete' => 0,
  'update' => 1,
  'create' => 2,
  _ => 3,
};

void sortSyncQueueWork(List<SyncQueueRow> work) {
  work.sort((a, b) {
    final typeCmp = a.entityType.compareTo(b.entityType);
    if (typeCmp != 0) return typeCmp;
    final idCmp = a.entityId.compareTo(b.entityId);
    if (idCmp != 0) return idCmp;
    final actionCmp = syncActionProcessOrder(
      a.action,
    ).compareTo(syncActionProcessOrder(b.action));
    if (actionCmp != 0) return actionCmp;
    return a.createdAt.compareTo(b.createdAt);
  });
}

class SyncEngine {
  SyncEngine({
    required this._db,
    required this._queue,
    required this._upload,
    required this._download,
    required this._youtubeTranscripts,
    SyncRetryPolicy? retryPolicy,
  }) : _retryPolicy = retryPolicy ?? SyncRetryPolicy();

  final AppDatabase _db;
  final SyncQueueRepository _queue;
  final SyncUploadService _upload;
  final SyncDownloadService _download;
  final YoutubeTranscriptsClient _youtubeTranscripts;

  /// Threshold, backoff, and clock for every retry decision in the drain
  /// (issue #752). Injectable so tests can pin wall time.
  final SyncRetryPolicy _retryPolicy;

  final InFlightOp<SyncResult> _drainFlight = InFlightOp<SyncResult>();
  var _drainAgain = false;
  var _resetFailedPending = false;

  Future<SyncResult> fullSync(SyncOptions options) async {
    final results = await Future.wait([
      processQueue(options),
      pullVocabulary(),
      pullCraftEntries(),
    ]);
    return results[0].merge(results[1]).merge(results[2]);
  }

  /// Pulls vocabulary items + contexts (ADR-0054 auto-pull exception).
  Future<SyncResult> pullVocabulary() => _download.downloadVocabulary();

  /// Pulls Craft 2.0 entries including soft-delete tombstones.
  Future<SyncResult> pullCraftEntries() => _download.downloadCraftEntries();

  /// Resets vocabulary cursors and re-pulls the full server word book without
  /// mirroring remote media rows (ADR-0054).
  Future<SyncResult> pullVocabularyFresh() =>
      _download.downloadVocabularyFresh();

  /// Drains the outbound sync queue.
  ///
  /// Concurrent callers coalesce onto one in-flight drain (plus one follow-up
  /// pass if enqueue happened while draining).
  Future<SyncResult> processQueue(SyncOptions options) async {
    if (options.resetFailed) {
      _resetFailedPending = true;
    }

    final existing = _drainFlight.pending;
    if (existing != null) {
      _drainAgain = true;
      return existing;
    }

    return _drainFlight.run(_drain);
  }

  Future<SyncResult> _drain(void Function() release) async {
    SyncResult last;
    do {
      _drainAgain = false;
      final resetFailed = _resetFailedPending;
      _resetFailedPending = false;
      last = await _drainOnce(SyncOptions(resetFailed: resetFailed));
    } while (_drainAgain);
    release();
    return last;
  }

  Future<SyncResult> _drainOnce(SyncOptions options) async {
    if (options.resetFailed) {
      final n = await _queue.resetFailed();
      if (n > 0) {
        _log.info('reset $n failed sync queue items');
      }
    }

    final pending = await _queue.pendingItems();
    final work = pending
        .where((row) => SyncEntityTypeWire.tryParse(row.entityType) != null)
        .where(_retryPolicy.backoffElapsed)
        .toList();
    sortSyncQueueWork(work);

    var synced = 0;
    var failed = 0;
    if (work.isEmpty) {
      return const SyncResult(success: true, synced: 0, failed: 0);
    }

    final byEntity = <String, List<SyncQueueRow>>{};
    for (final item in work) {
      byEntity
          .putIfAbsent('${item.entityType}\u0000${item.entityId}', () => [])
          .add(item);
    }
    final groups = byEntity.values.toList(growable: false);
    const maxConcurrency = 4;
    final workerCount = math.min(maxConcurrency, groups.length);
    var nextIndex = 0;

    Future<void> runWorker() async {
      while (nextIndex < groups.length) {
        final group = groups[nextIndex++];
        for (final item in group) {
          final ok = await _processOne(item);
          if (ok) {
            synced++;
          } else {
            failed++;
          }
        }
      }
    }

    await Future.wait([for (var i = 0; i < workerCount; i++) runWorker()]);

    return SyncResult(success: failed == 0, synced: synced, failed: failed);
  }

  Future<bool> _processYoutubeUploadRetry(
    SyncYoutubeUploadRetry retry,
    SyncQueueRow item,
  ) async {
    await retry.processRetry(
      rowId: item.id,
      storedPayloadJson: item.payloadJson,
      upload: retry.toUploadCall(_youtubeTranscripts),
      removeByIdIfPayload: _queue.removeByIdIfPayload,
    );
    _log.info(
      'youtube_upload retry accepted for ${retry.videoId}/${retry.language} '
      '(source=${retry.source}, ${retry.timeline.length} lines)',
    );
    return true;
  }

  Future<void> _dropQueueRow(SyncQueueRow item) async {
    if (item.payloadJson == null) {
      await _queue.removeById(item.id);
    } else {
      await _queue.removeByIdIfPayload(item.id, item.payloadJson!);
    }
  }

  /// Removes the queue row after its job succeeded.
  Future<bool> _completeQueueRow(SyncQueueRow item) async {
    await _queue.removeById(item.id);
    return true;
  }

  /// Uploads the live local row for an upsert job.
  ///
  /// The queue row is dropped when the local row is gone — the payload-aware
  /// guard keeps a row whose payload a producer refreshed while the drain was
  /// reading it.
  ///
  /// [label] names the entity in the missing-row log line.
  Future<bool> _uploadLiveRow<T>({
    required SyncQueueRow item,
    required String label,
    required Future<T?> Function() readRow,
    required Future<void> Function(T row, int completeQueueRowId) upload,
  }) async {
    final row = await readRow();
    if (row == null) {
      _log.warning('sync $label: missing locally, drop queue row');
      await _dropQueueRow(item);
      return true;
    }
    await upload(row, item.id);
    return true;
  }

  Future<bool> _processOne(SyncQueueRow item) async {
    final job = SyncQueueJob.decode(item);
    if (job == null) {
      _log.warning(
        'sync ${item.entityType}:${item.entityId} ${item.action}: '
        'undecodable queue row, drop',
      );
      await _dropQueueRow(item);
      return true;
    }

    try {
      switch (job) {
        case SyncAudioDelete(:final id):
          await _upload.deleteAudio(id);
        case SyncVideoDelete(:final id):
          await _upload.deleteVideo(id);
        case SyncRecordingDelete(:final id):
          await _upload.deleteRecording(id);
        case SyncYoutubeSubscriptionDelete():
          break;
        case SyncVocabularyItemDelete(:final id):
          await _upload.deleteVocabularyItem(id);
        case SyncVocabularyContextDelete(:final id):
          await _upload.deleteVocabularyContext(id);
        case SyncCraftEntryDelete(:final id):
          await _upload.deleteCraftEntry(id);

        case SyncAudioUpsert(:final id):
          return await _uploadLiveRow(
            item: item,
            label: 'audio $id',
            readRow: () => MediaRegistry(_db).getAudioById(id),
            upload: (row, queueId) =>
                _upload.uploadAudio(row, completeQueueRowId: queueId),
          );
        case SyncVideoUpsert(:final id):
          final retry = await SyncQueueJob.decodeYoutubeUploadRetry(
            item.payloadJson,
          );
          if (retry != null) {
            return await _processYoutubeUploadRetry(retry, item);
          }
          return await _uploadLiveRow(
            item: item,
            label: 'video $id',
            readRow: () => MediaRegistry(_db).getVideoById(id),
            upload: (row, queueId) =>
                _upload.uploadVideo(row, completeQueueRowId: queueId),
          );
        case SyncRecordingUpsert(:final id):
          return await _uploadLiveRow(
            item: item,
            label: 'recording $id',
            readRow: () => _db.recordingDao.getById(id),
            upload: (row, queueId) =>
                _upload.uploadRecording(row, completeQueueRowId: queueId),
          );
        case SyncVocabularyItemUpsert(:final id):
          return await _uploadLiveRow(
            item: item,
            label: 'vocabulary item $id',
            readRow: () => _db.vocabularyItemDao.getById(id),
            upload: (row, queueId) =>
                _upload.uploadVocabularyItem(row, completeQueueRowId: queueId),
          );
        case SyncVocabularyContextUpsert(:final id):
          return await _uploadLiveRow(
            item: item,
            label: 'vocabulary context $id',
            readRow: () => _db.vocabularyContextDao.getById(id),
            upload: (row, queueId) => _upload.uploadVocabularyContext(
              row,
              completeQueueRowId: queueId,
            ),
          );
        case SyncCraftEntryUpsert(:final id):
          return await _uploadLiveRow(
            item: item,
            label: 'craft entry $id',
            readRow: () => _db.craftEntryDao.getById(id),
            upload: (row, queueId) =>
                _upload.uploadCraftEntry(row, completeQueueRowId: queueId),
          );
        case SyncYoutubeSubscriptionUpsert():
          break;

        case SyncYoutubeUploadRetry():
          return await _processYoutubeUploadRetry(job, item);
      }

      return await _completeQueueRow(item);
    } on SyncDuplicateMissingError catch (e, st) {
      _log.warning(
        'sync permanently failed ${item.entityType}:${item.entityId} '
        '${item.action} (duplicate create but GET 404)',
        e,
        st,
      );
      try {
        await _queue.markPermanentlyFailed(item.id, error: '$e');
      } catch (markError, markSt) {
        _log.warning(
          'sync markPermanentlyFailed failed for queue ${item.id}',
          markError,
          markSt,
        );
      }
      return false;
    } catch (e, st) {
      _log.warning(
        'sync failed ${item.entityType}:${item.entityId} ${item.action}',
        e,
        st,
      );
      try {
        await _queue.markAttempted(item.id, error: '$e');
      } catch (markError, markSt) {
        _log.warning(
          'sync markAttempted failed for queue ${item.id}',
          markError,
          markSt,
        );
      }
      return false;
    }
  }
}
