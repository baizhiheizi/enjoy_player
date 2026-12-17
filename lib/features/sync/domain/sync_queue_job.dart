/// Typed seam for `sync_queue` payloads (issue #718).
library;

import 'dart:convert';

import 'package:enjoy_player/core/json/gated_json_decode.dart';
import 'package:enjoy_player/core/json/json_cast.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';

part 'sync_queue_job/delete_jobs.dart';
part 'sync_queue_job/upsert_jobs.dart';
part 'sync_queue_job/youtube_upload_retry.dart';

/// The `sync_queue` wire columns a [SyncQueueJob] persists to.
final class SyncQueueJobWire {
  const SyncQueueJobWire({
    required this.entityType,
    required this.entityId,
    required this.action,
    this.payloadJson,
  });

  final String entityType;
  final String entityId;
  final String action;
  final String? payloadJson;

  @override
  bool operator ==(Object other) =>
      other is SyncQueueJobWire &&
      other.entityType == entityType &&
      other.entityId == entityId &&
      other.action == action &&
      other.payloadJson == payloadJson;

  @override
  int get hashCode => Object.hash(entityType, entityId, action, payloadJson);
}

/// Job-shaped entry of the typed enqueue seam.
typedef SyncEnqueueJobFn = Future<void> Function(SyncQueueJob job);

/// A typed `sync_queue` job: one variant per producible row kind.
sealed class SyncQueueJob {
  const SyncQueueJob();

  /// The `sync_queue` wire columns for this job; must be pure and byte-stable.
  SyncQueueJobWire encode();

  /// Builds the delete job for [type] — deletes carry no payload snapshot.
  static SyncQueueJob deleteFor(SyncEntityType type, String id) =>
      switch (type) {
        SyncEntityType.audio => SyncAudioDelete(id: id),
        SyncEntityType.video => SyncVideoDelete(id: id),
        SyncEntityType.recording => SyncRecordingDelete(id: id),
        SyncEntityType.youtubeSubscription => SyncYoutubeSubscriptionDelete(
          id: id,
        ),
        SyncEntityType.vocabularyItem => SyncVocabularyItemDelete(id: id),
        SyncEntityType.vocabularyContext => SyncVocabularyContextDelete(id: id),
        SyncEntityType.craftEntry => SyncCraftEntryDelete(id: id),
      };

  /// Interprets persisted wire columns as a typed job, or `null` when unknown.
  static SyncQueueJob? decode({
    required String entityType,
    required String entityId,
    required String action,
    String? payloadJson,
  }) {
    final type = SyncEntityTypeWire.tryParse(entityType);
    final parsedAction = SyncActionWire.tryParse(action);
    if (type == null || parsedAction == null) return null;

    if (parsedAction == SyncAction.delete) {
      return deleteFor(type, entityId);
    }

    return switch (type) {
      SyncEntityType.audio => SyncAudioUpsert(
        id: entityId,
        action: parsedAction,
        payloadJson: payloadJson,
      ),
      SyncEntityType.video => SyncVideoUpsert(
        id: entityId,
        action: parsedAction,
        payloadJson: payloadJson,
      ),
      SyncEntityType.recording => SyncRecordingUpsert(
        id: entityId,
        action: parsedAction,
        payloadJson: payloadJson,
      ),
      SyncEntityType.youtubeSubscription => SyncYoutubeSubscriptionUpsert(
        id: entityId,
        action: parsedAction,
        payloadJson: payloadJson,
      ),
      SyncEntityType.vocabularyItem => SyncVocabularyItemUpsert(
        id: entityId,
        action: parsedAction,
        payloadJson: payloadJson,
      ),
      SyncEntityType.vocabularyContext => SyncVocabularyContextUpsert(
        id: entityId,
        action: parsedAction,
        payloadJson: payloadJson,
      ),
      SyncEntityType.craftEntry => SyncCraftEntryUpsert(
        id: entityId,
        action: parsedAction,
        payloadJson: payloadJson,
      ),
    };
  }

  /// Resolves a `youtube_upload` retry from a `video` upsert [payloadJson], or
  /// returns `null` for plain video payloads and malformed retries.
  static Future<SyncYoutubeUploadRetry?> decodeYoutubeUploadRetry(
    String? payloadJson,
  ) => _decodeYoutubeUploadRetry(payloadJson);
}
