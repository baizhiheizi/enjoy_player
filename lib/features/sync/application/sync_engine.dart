import 'dart:async';
import 'dart:io' show SocketException;
import 'dart:math' as math;

import 'package:http/http.dart' as http;

import 'package:enjoy_player/core/application/in_flight_op.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/data/api/api_exception.dart';
import 'package:enjoy_player/data/api/http_resilience.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/media_registry.dart';
import 'package:enjoy_player/features/sync/data/sync_download_service.dart';
import 'package:enjoy_player/features/sync/data/sync_queue_repository.dart';
import 'package:enjoy_player/features/sync/data/sync_retry_queries.dart';
import 'package:enjoy_player/features/sync/data/sync_upload_service.dart';
import 'package:enjoy_player/features/sync/domain/sync_queue_job.dart';
import 'package:enjoy_player/features/sync/domain/sync_retry_policy.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';

final _log = logNamed('sync');

enum SyncFailureKind {
  /// Offline / transport failure — pause drain without incrementing `retryCount`.
  offline,

  /// Transient server error (408, 429, 5xx) — retry with jittered backoff.
  transient,

  /// Deterministic failure (non-401/408/429 4xx or unrecoverable conflict).
  permanent,
}

enum _SyncItemOutcome { synced, failed, offline, cancelled }

/// Classifies an outbound sync error for retry, pause, or permanent-failure policy.
SyncFailureKind classifySyncError(Object error) {
  if (error is SyncDuplicateMissingError) {
    return SyncFailureKind.permanent;
  }
  if (error is SocketException ||
      error is TimeoutException ||
      error is http.ClientException) {
    return SyncFailureKind.offline;
  }
  if (error is ApiException) {
    final status = error.statusCode;
    // Pause on transport-less or auth-expired errors so retry budgets aren't burned.
    if (status == null || status == 401) {
      return SyncFailureKind.offline;
    }
    if (status == 408 || status == 429 || status >= 500) {
      return SyncFailureKind.transient;
    }
    if (status >= 400 && status < 500) {
      return SyncFailureKind.permanent;
    }
  }
  return SyncFailureKind.transient;
}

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
    SyncRetryPolicy? retryPolicy,
    this._getSessionGeneration,
    this._onCancelInFlight,
  }) : _retryPolicy =
           retryPolicy ??
           SyncRetryPolicy(jitterRatio: SyncRetryPolicy.defaultJitterRatio);

  final AppDatabase _db;
  final SyncQueueRepository _queue;
  final SyncUploadService _upload;
  final SyncDownloadService _download;
  final SyncRetryPolicy _retryPolicy;
  final int Function()? _getSessionGeneration;
  final void Function()? _onCancelInFlight;

  final InFlightOp<SyncResult> _drainFlight = InFlightOp<SyncResult>();
  Timer? _retryTimer;
  HttpCancelToken? _activeDrainToken;
  var _drainAgain = false;
  var _resetFailedPending = false;
  var _lastDrainHitOffline = false;
  var _lastDrainCancelled = false;
  var _disposed = false;

  /// Cancels any pending retry timer, aborts the active drain token, and
  /// prevents future scheduling or item dispatches.
  void dispose() {
    _disposed = true;
    _retryTimer?.cancel();
    _retryTimer = null;
    _activeDrainToken?.cancel();
    _activeDrainToken = null;
    _onCancelInFlight?.call();
  }

  bool _isDrainCancelled(HttpCancelToken drainToken, int? originGeneration) =>
      _disposed ||
      drainToken.isCancelled ||
      (originGeneration != null &&
          _getSessionGeneration?.call() != originGeneration);

  /// Pushes queued local mutations strictly before pulling remote changes.
  Future<SyncResult> fullSync(SyncOptions options) async {
    final push = await processQueue(options);
    if (_lastDrainHitOffline || _lastDrainCancelled || _disposed) {
      return push;
    }
    final pulls = await Future.wait([pullVocabulary(), pullCraftEntries()]);
    return push.merge(pulls[0]).merge(pulls[1]);
  }

  /// Triggers an immediate queue drain when network connectivity resumes.
  Future<SyncResult> triggerConnectivityResume() =>
      processQueue(const SyncOptions());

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
  /// pass if enqueue happened while draining or a blocking delete succeeded).
  Future<SyncResult> processQueue(SyncOptions options) async {
    if (_disposed) {
      return const SyncResult(success: false, synced: 0, failed: 0);
    }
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
    SyncResult? combined;
    do {
      _drainAgain = false;
      final resetFailed = _resetFailedPending;
      _resetFailedPending = false;
      final pass = await _drainOnce(SyncOptions(resetFailed: resetFailed));
      combined = combined == null ? pass : combined.merge(pass);
    } while (_drainAgain &&
        !_lastDrainHitOffline &&
        !_lastDrainCancelled &&
        !_disposed);
    release();
    return combined;
  }

  Future<SyncResult> _drainOnce(SyncOptions options) async {
    _retryTimer?.cancel();
    _retryTimer = null;
    _lastDrainHitOffline = false;
    _lastDrainCancelled = false;

    final drainToken = HttpCancelToken();
    _activeDrainToken = drainToken;
    final originGeneration = _getSessionGeneration?.call();

    if (_isDrainCancelled(drainToken, originGeneration)) {
      _lastDrainCancelled = true;
      return const SyncResult(success: false, synced: 0, failed: 0);
    }

    if (options.resetFailed) {
      final n = await _queue.resetFailed();
      if (n > 0) {
        _log.info('reset $n failed sync queue items');
      }
      if (_isDrainCancelled(drainToken, originGeneration)) {
        _lastDrainCancelled = true;
        return const SyncResult(success: false, synced: 0, failed: 0);
      }
    }

    final eligible = await _queue.eligibleItems(policy: _retryPolicy);
    if (_isDrainCancelled(drainToken, originGeneration)) {
      _lastDrainCancelled = true;
      return const SyncResult(success: false, synced: 0, failed: 0);
    }
    final work = eligible
        .where((row) => SyncEntityTypeWire.tryParse(row.entityType) != null)
        .toList();
    sortSyncQueueWork(work);

    var synced = 0;
    var failed = 0;
    var hitOffline = false;
    var cancelled = false;
    var unblockedDelete = false;
    if (work.isEmpty) {
      await _scheduleNextRetryTimer(hitOffline: false);
      if (identical(_activeDrainToken, drainToken)) _activeDrainToken = null;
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
      while (!hitOffline && !cancelled && nextIndex < groups.length) {
        if (_isDrainCancelled(drainToken, originGeneration)) {
          cancelled = true;
          break;
        }
        final group = groups[nextIndex++];
        for (final item in group) {
          if (hitOffline || _isDrainCancelled(drainToken, originGeneration)) {
            cancelled =
                cancelled || _isDrainCancelled(drainToken, originGeneration);
            break;
          }
          final outcome = await _processOne(
            item,
            drainToken: drainToken,
            originGeneration: originGeneration,
          );
          switch (outcome) {
            case _SyncItemOutcome.synced:
              synced++;
              if (item.action == 'delete') unblockedDelete = true;
            case _SyncItemOutcome.failed:
              failed++;
            case _SyncItemOutcome.offline:
              failed++;
              hitOffline = true;
            case _SyncItemOutcome.cancelled:
              cancelled = true;
          }
          // Stop this entity group after any non-success so a create/update
          // never races ahead of a failed or backing-off DELETE.
          if (outcome != _SyncItemOutcome.synced) {
            break;
          }
          if (_isDrainCancelled(drainToken, originGeneration)) {
            cancelled = true;
            break;
          }
        }
      }
    }

    await Future.wait([for (var i = 0; i < workerCount; i++) runWorker()]);
    if (identical(_activeDrainToken, drainToken)) {
      _activeDrainToken = null;
    }
    _lastDrainHitOffline = hitOffline;
    _lastDrainCancelled = cancelled;
    if (unblockedDelete && !hitOffline && !cancelled && !_disposed) {
      _drainAgain = true;
    }

    await _scheduleNextRetryTimer(hitOffline: hitOffline || cancelled);

    return SyncResult(
      success: failed == 0 && !cancelled,
      synced: synced,
      failed: failed,
    );
  }

  Future<void> _scheduleNextRetryTimer({required bool hitOffline}) async {
    _retryTimer?.cancel();
    _retryTimer = null;
    if (_disposed || hitOffline) return;

    final Duration? nextDelay;
    try {
      final waiting = await _queue.waitingBackoffItems(policy: _retryPolicy);
      nextDelay = _retryPolicy.nextBackoffDelay(waiting);
    } catch (e, st) {
      _log.fine('sync retry timer scan failed', e, st);
      return;
    }

    if (_disposed || nextDelay == null) return;
    final effectiveDelay = nextDelay < const Duration(milliseconds: 50)
        ? const Duration(milliseconds: 50)
        : nextDelay;
    _retryTimer = Timer(effectiveDelay, () {
      _retryTimer = null;
      if (!_disposed) {
        unawaited(processQueue(const SyncOptions()));
      }
    });
  }

  Future<_SyncItemOutcome> _processYoutubeUploadRetry(
    SyncYoutubeUploadRetry retry,
    SyncQueueRow item,
  ) async {
    await _upload.uploadYoutubeTranscriptRetry(
      retry,
      beforeAck: () => _queue.removeByIdIfWatermark(item.id, item.createdAt),
    );
    _log.info(
      'youtube_upload retry accepted for ${retry.videoId}/${retry.language} '
      '(source=${retry.source}, ${retry.timeline.length} lines)',
    );
    return _SyncItemOutcome.synced;
  }

  Future<void> _dropQueueRow(SyncQueueRow item) =>
      _queue.removeByIdIfWatermark(item.id, item.createdAt);

  /// Removes the queue row after its job succeeded when its watermark still matches.
  Future<_SyncItemOutcome> _completeQueueRow(SyncQueueRow item) async {
    await _queue.removeByIdIfWatermark(item.id, item.createdAt);
    return _SyncItemOutcome.synced;
  }

  /// Uploads the live local row for an upsert job.
  Future<_SyncItemOutcome> _uploadLiveRow<T>({
    required SyncQueueRow item,
    required String label,
    required Future<T?> Function() readRow,
    required Future<void> Function(T row, Future<bool> Function() beforeAck)
    upload,
  }) async {
    final row = await readRow();
    if (row == null) {
      _log.warning('sync $label: missing locally, drop queue row');
      await _dropQueueRow(item);
      return _SyncItemOutcome.synced;
    }
    await upload(
      row,
      () => _queue.removeByIdIfWatermark(item.id, item.createdAt),
    );
    return _SyncItemOutcome.synced;
  }

  Future<_SyncItemOutcome> _processOne(
    SyncQueueRow item, {
    required HttpCancelToken drainToken,
    required int? originGeneration,
  }) async {
    if (_isDrainCancelled(drainToken, originGeneration)) {
      return _SyncItemOutcome.cancelled;
    }

    final job = SyncQueueJob.decode(
      entityType: item.entityType,
      entityId: item.entityId,
      action: item.action,
      payloadJson: item.payloadJson,
    );
    if (job == null) {
      _log.warning(
        'sync ${item.entityType}:${item.entityId} ${item.action}: '
        'undecodable queue row, drop',
      );
      await _dropQueueRow(item);
      return _SyncItemOutcome.synced;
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
            upload: (row, beforeAck) =>
                _upload.uploadAudio(row, beforeAck: beforeAck),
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
            upload: (row, beforeAck) =>
                _upload.uploadVideo(row, beforeAck: beforeAck),
          );
        case SyncRecordingUpsert(:final id):
          return await _uploadLiveRow(
            item: item,
            label: 'recording $id',
            readRow: () => _db.recordingDao.getById(id),
            upload: (row, beforeAck) =>
                _upload.uploadRecording(row, beforeAck: beforeAck),
          );
        case SyncVocabularyItemUpsert(:final id):
          return await _uploadLiveRow(
            item: item,
            label: 'vocabulary item $id',
            readRow: () => _db.vocabularyItemDao.getById(id),
            upload: (row, beforeAck) =>
                _upload.uploadVocabularyItem(row, beforeAck: beforeAck),
          );
        case SyncVocabularyContextUpsert(:final id):
          return await _uploadLiveRow(
            item: item,
            label: 'vocabulary context $id',
            readRow: () => _db.vocabularyContextDao.getById(id),
            upload: (row, beforeAck) =>
                _upload.uploadVocabularyContext(row, beforeAck: beforeAck),
          );
        case SyncCraftEntryUpsert(:final id):
          return await _uploadLiveRow(
            item: item,
            label: 'craft entry $id',
            readRow: () => _db.craftEntryDao.getById(id),
            upload: (row, beforeAck) =>
                _upload.uploadCraftEntry(row, beforeAck: beforeAck),
          );

        case SyncYoutubeUploadRetry():
          return await _processYoutubeUploadRetry(job, item);
      }

      if (_isDrainCancelled(drainToken, originGeneration)) {
        return _SyncItemOutcome.cancelled;
      }
      return await _completeQueueRow(item);
    } catch (e, st) {
      if (e is http.RequestAbortedException ||
          _isDrainCancelled(drainToken, originGeneration)) {
        _log.info(
          'sync cancelled ${item.entityType}:${item.entityId} ${item.action}',
        );
        return _SyncItemOutcome.cancelled;
      }
      final kind = classifySyncError(e);
      switch (kind) {
        case SyncFailureKind.offline:
          _log.warning(
            'sync paused (offline/auth) ${item.entityType}:${item.entityId} '
            '${item.action}',
            e,
            st,
          );
          return _SyncItemOutcome.offline;
        case SyncFailureKind.permanent:
          _log.warning(
            'sync permanently failed ${item.entityType}:${item.entityId} '
            '${item.action}',
            e,
            st,
          );
          try {
            await _queue.markPermanentlyFailed(
              item.id,
              error: '$e',
              expectedCreatedAt: item.createdAt,
            );
          } catch (markError, markSt) {
            _log.warning(
              'sync markPermanentlyFailed failed for queue ${item.id}',
              markError,
              markSt,
            );
          }
          return _SyncItemOutcome.failed;
        case SyncFailureKind.transient:
          _log.warning(
            'sync failed ${item.entityType}:${item.entityId} ${item.action}',
            e,
            st,
          );
          try {
            await _queue.markAttempted(
              item.id,
              error: '$e',
              expectedCreatedAt: item.createdAt,
            );
          } catch (markError, markSt) {
            _log.warning(
              'sync markAttempted failed for queue ${item.id}',
              markError,
              markSt,
            );
          }
          return _SyncItemOutcome.failed;
      }
    }
  }
}
