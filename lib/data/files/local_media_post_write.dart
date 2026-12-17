/// Shared post-write finalization for newly imported or rewritten local media.
library;

import 'dart:async';

import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/files/app_managed_media_gc.dart';
import 'package:enjoy_player/data/files/file_storage.dart';
import 'package:enjoy_player/data/files/media_duration_probe.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';

Future<String> finalizeLocalMediaWrite({
  required AppDatabase db,
  required FileStorage storage,
  required String id,
  required SyncEntityType entityType,
  required String? previousUri,
  required String currentUri,
  required String durationProbeInput,
  required bool isUpdate,
  SyncEnqueueFn? enqueueSync,
}) async {
  if (previousUri != null && previousUri != currentUri) {
    await deleteAppManagedMediaIfUnreferenced(
      db: db,
      storage: storage,
      fileUri: previousUri,
    );
  }
  unawaited(
    probeAndPatchMediaDuration(
      db,
      id,
      durationProbeInput,
      enqueueSync: enqueueSync,
    ),
  );
  await enqueueSync?.call(
    entityType,
    id,
    isUpdate ? SyncAction.update : SyncAction.create,
  );
  return id;
}
