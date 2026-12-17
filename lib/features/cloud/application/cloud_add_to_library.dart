/// Copies a remote row into local Drift so it appears in the Library.
library;

import 'package:drift/drift.dart' show Value;
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/media_registry.dart';
import 'package:enjoy_player/features/cloud/domain/remote_library_item.dart';
import 'package:enjoy_player/features/library/domain/media.dart';
import 'package:enjoy_player/features/sync/data/sync_serializers.dart';

class CloudAddToLibrary {
  CloudAddToLibrary(this._db);

  final AppDatabase _db;

  Future<bool> isInLibrary(RemoteLibraryItem item) {
    final registry = MediaRegistry(_db);
    return item.isVideo
        ? registry.existsVideoById(item.id)
        : registry.existsAudioById(item.id);
  }

  Stream<Set<String>> watchLibraryIds({required bool isVideo}) {
    final registry = MediaRegistry(_db);
    return registry.watchAllIds(isVideo ? MediaKind.video : MediaKind.audio);
  }

  /// Inserts metadata from the remote payload, preserving any existing local
  /// file link (`localUri`, `bookmarkData`, `localMtimeMs`) if the row already
  /// exists locally.
  Future<void> add(RemoteLibraryItem item) {
    final registry = MediaRegistry(_db);
    return _db.transaction(() async {
      if (item.isVideo) {
        final row = item.videoRow ?? videoRowFromServerJson(item.rawJson);
        final existing = await registry.getVideoById(row.id);
        await registry.upsertVideo(
          existing == null
              ? row
              : row.copyWith(
                  localUri: Value(row.localUri ?? existing.localUri),
                  bookmarkData: Value(
                    row.bookmarkData ?? existing.bookmarkData,
                  ),
                  localMtimeMs: Value(
                    row.localMtimeMs ?? existing.localMtimeMs,
                  ),
                ),
        );
        return;
      }
      final row = item.audioRow ?? audioRowFromServerJson(item.rawJson);
      final existing = await registry.getAudioById(row.id);
      await registry.upsertAudio(
        existing == null
            ? row
            : row.copyWith(
                localUri: Value(row.localUri ?? existing.localUri),
                bookmarkData: Value(row.bookmarkData ?? existing.bookmarkData),
                localMtimeMs: Value(row.localMtimeMs ?? existing.localMtimeMs),
              ),
      );
    });
  }
}
