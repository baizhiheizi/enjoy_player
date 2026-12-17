part of '../sync_queue_job.dart';

/// Upsert (create/update) jobs: the drain re-reads the live row on execution.
sealed class SyncUpsertJob extends SyncQueueJob {
  const SyncUpsertJob({
    required this.id,
    required this.action,
    this.payloadJson,
  }) : assert(
         action == SyncAction.create || action == SyncAction.update,
         'Upsert jobs are create/update only; use the Delete variant',
       );

  /// The local entity id this job upserts.
  final String id;

  final SyncAction action;

  /// Optional payload snapshot carried by the queue row.
  final String? payloadJson;

  /// The synced entity kind this job upserts.
  SyncEntityType get entityType;

  @override
  SyncQueueJobWire encode() => SyncQueueJobWire(
    entityType: entityType.wireName,
    entityId: id,
    action: action.wireName,
    payloadJson: payloadJson,
  );
}

/// Audio metadata upsert (`entityType: audio`).
final class SyncAudioUpsert extends SyncUpsertJob {
  const SyncAudioUpsert({
    required super.id,
    required super.action,
    super.payloadJson,
  });

  @override
  SyncEntityType get entityType => SyncEntityType.audio;
}

/// Video metadata upsert (`entityType: video`).
final class SyncVideoUpsert extends SyncUpsertJob {
  const SyncVideoUpsert({
    required super.id,
    required super.action,
    super.payloadJson,
  });

  @override
  SyncEntityType get entityType => SyncEntityType.video;
}

/// Recording metadata upsert (`entityType: recording`).
final class SyncRecordingUpsert extends SyncUpsertJob {
  const SyncRecordingUpsert({
    required super.id,
    required super.action,
    super.payloadJson,
  });

  @override
  SyncEntityType get entityType => SyncEntityType.recording;
}

/// Vocabulary item upsert (`entityType: vocabulary_item`, ADR-0054).
final class SyncVocabularyItemUpsert extends SyncUpsertJob {
  const SyncVocabularyItemUpsert({
    required super.id,
    required super.action,
    super.payloadJson,
  });

  @override
  SyncEntityType get entityType => SyncEntityType.vocabularyItem;
}

/// Vocabulary context upsert (`entityType: vocabulary_context`, ADR-0054).
final class SyncVocabularyContextUpsert extends SyncUpsertJob {
  const SyncVocabularyContextUpsert({
    required super.id,
    required super.action,
    super.payloadJson,
  });

  @override
  SyncEntityType get entityType => SyncEntityType.vocabularyContext;
}

/// YouTube channel subscription upsert (`entityType: youtube_subscription`).
final class SyncYoutubeSubscriptionUpsert extends SyncUpsertJob {
  const SyncYoutubeSubscriptionUpsert({
    required super.id,
    required super.action,
    super.payloadJson,
  });

  @override
  SyncEntityType get entityType => SyncEntityType.youtubeSubscription;
}

/// Craft entry upsert (`entityType: craft_entry`).
final class SyncCraftEntryUpsert extends SyncUpsertJob {
  const SyncCraftEntryUpsert({
    required super.id,
    required super.action,
    super.payloadJson,
  });

  @override
  SyncEntityType get entityType => SyncEntityType.craftEntry;
}
