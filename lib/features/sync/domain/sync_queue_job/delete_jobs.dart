part of '../sync_queue_job.dart';

/// Delete jobs: cloud DELETE for the entity id. The wire payload is always
/// null (nothing to snapshot). Sealed so the drain switch stays exhaustive
/// over the leaf variants.
sealed class SyncDeleteJob extends SyncQueueJob {
  const SyncDeleteJob({required this.id});

  /// The local entity id this job deletes.
  final String id;

  /// The synced entity kind this job deletes.
  SyncEntityType get entityType;

  @override
  SyncQueueJobWire encode() => SyncQueueJobWire(
    entityType: entityType.wireName,
    entityId: id,
    action: SyncAction.delete.wireName,
  );
}

/// Audio metadata deletion (`entityType: audio`).
final class SyncAudioDelete extends SyncDeleteJob {
  const SyncAudioDelete({required super.id});

  @override
  SyncEntityType get entityType => SyncEntityType.audio;
}

/// Video metadata deletion (`entityType: video`).
final class SyncVideoDelete extends SyncDeleteJob {
  const SyncVideoDelete({required super.id});

  @override
  SyncEntityType get entityType => SyncEntityType.video;
}

/// Recording metadata deletion (`entityType: recording`).
final class SyncRecordingDelete extends SyncDeleteJob {
  const SyncRecordingDelete({required super.id});

  @override
  SyncEntityType get entityType => SyncEntityType.recording;
}

/// Subscription deletion is local-only: the drain removes the queue row
/// without a cloud API call.
final class SyncYoutubeSubscriptionDelete extends SyncDeleteJob {
  const SyncYoutubeSubscriptionDelete({required super.id});

  @override
  SyncEntityType get entityType => SyncEntityType.youtubeSubscription;
}

/// Vocabulary item deletion (`entityType: vocabulary_item`, ADR-0054).
final class SyncVocabularyItemDelete extends SyncDeleteJob {
  const SyncVocabularyItemDelete({required super.id});

  @override
  SyncEntityType get entityType => SyncEntityType.vocabularyItem;
}

/// Vocabulary context deletion (`entityType: vocabulary_context`, ADR-0054).
final class SyncVocabularyContextDelete extends SyncDeleteJob {
  const SyncVocabularyContextDelete({required super.id});

  @override
  SyncEntityType get entityType => SyncEntityType.vocabularyContext;
}

final class SyncCraftEntryDelete extends SyncDeleteJob {
  const SyncCraftEntryDelete({required super.id});

  @override
  SyncEntityType get entityType => SyncEntityType.craftEntry;
}
