/// Data-layer snapshot + pending-flip helper for outbound sync queue jobs.
library;

import 'dart:convert';

import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/media_registry.dart';
import 'package:enjoy_player/features/sync/data/sync_serializers.dart';
import 'package:enjoy_player/features/sync/domain/sync_queue_job.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';

/// Marks the live row for [type] as `pending` (or snapshots subscription rows)
/// and returns the typed upsert job, or `null` when missing locally.
Future<SyncQueueJob?> snapshotUpsert(
  AppDatabase db,
  SyncEntityType type,
  String id,
  SyncAction action,
) async {
  assert(
    action == SyncAction.create || action == SyncAction.update,
    'Upsert snapshots are create/update only; use SyncQueueJob.deleteFor',
  );
  final registry = MediaRegistry(db);
  switch (type) {
    case SyncEntityType.audio:
      if (!await registry.markAudioSyncPending(id)) return null;
      return SyncAudioUpsert(id: id, action: action);
    case SyncEntityType.video:
      if (!await registry.markVideoSyncPending(id)) return null;
      return SyncVideoUpsert(id: id, action: action);
    case SyncEntityType.recording:
      if (!await db.recordingDao.markSyncPending(id)) return null;
      return SyncRecordingUpsert(id: id, action: action);
    case SyncEntityType.youtubeSubscription:
      final sub = await db.youtubeChannelSubscriptionDao.getByChannelId(id);
      if (sub == null) return null;
      return SyncYoutubeSubscriptionUpsert(
        id: sub.channelId,
        action: action,
        payloadJson: jsonEncode(prepareForSyncSubscriptionMap(sub)),
      );
    case SyncEntityType.vocabularyItem:
      if (!await db.vocabularyItemDao.markSyncPending(id)) return null;
      return SyncVocabularyItemUpsert(id: id, action: action);
    case SyncEntityType.vocabularyContext:
      if (!await db.vocabularyContextDao.markSyncPending(id)) return null;
      return SyncVocabularyContextUpsert(id: id, action: action);
    case SyncEntityType.craftEntry:
      if (!await db.craftEntryDao.markSyncPending(id)) return null;
      return SyncCraftEntryUpsert(id: id, action: action);
  }
}
