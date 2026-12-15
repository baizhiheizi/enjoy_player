/// Retained Mini-Echo take files: the per-user take directory, staged
/// retention of a recorded take, pending-delete bookkeeping for tombstoned
/// entries, and the orphan sweep.
///
/// A PORO over a narrow scope seam — closures over mounted state, the
/// current user, and lazy database reads, never a raw `Ref`. Mounted-gating
/// stays controller policy inside those closures.
library;

import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/utils/file_cleanup.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';

final _takeLog = logNamed('craft.takes');

/// The state + dependency seam between [CraftTakeStore] and the owning
/// controller: closures the controller binds to its own live state and
/// provider reads — never a raw `Ref`.
final class CraftTakeScope {
  CraftTakeScope({
    required this.isMounted,
    required this.readCurrentUserId,
    required this.readDatabase,
    required this.hasPendingTombstoneTimer,
    required this.recoverPendingTombstones,
  });

  /// Whether the controller is still mounted; the store skips file work
  /// when it is not.
  final bool Function() isMounted;

  final String? Function() readCurrentUserId;

  final AppDatabase Function() readDatabase;

  /// Whether [entryId] currently has an active tombstone undo timer.
  final bool Function(String entryId) hasPendingTombstoneTimer;

  /// Recovers persisted tombstones for [userId] before an orphan sweep.
  final Future<void> Function(String userId, AppDatabase db)
  recoverPendingTombstones;
}

final RegExp _unsafePathCharPattern = RegExp(r'[^A-Za-z0-9_-]');

final class CraftTakeStore {
  CraftTakeStore({
    required this.scope,
    Future<Directory> Function()? resolveSupportDirectory,
  }) : _resolveSupportDirectory =
           resolveSupportDirectory ?? getApplicationSupportDirectory;

  final CraftTakeScope scope;
  final Future<Directory> Function() _resolveSupportDirectory;

  final Map<String, ({String? userId, String? takePath})>
  _pendingDeletedTakePaths = {};

  /// Sanitizes an entry id for use as one path component.
  static String safeComponent(String value) {
    final sanitized = value.replaceAll(_unsafePathCharPattern, '_');
    return sanitized.isEmpty ? 'entry' : sanitized;
  }

  /// Records that [entryId]'s retained take must survive until its
  /// tombstone finalizes, then be deleted.
  void recordPendingDelete(String entryId, {String? userId, String? takePath}) {
    _pendingDeletedTakePaths[entryId] = (userId: userId, takePath: takePath);
  }

  /// Drops the pending-delete record for [entryId] without deleting the take.
  void clearPendingDelete(String entryId) {
    _pendingDeletedTakePaths.remove(entryId);
  }

  Future<Directory> userTakesDirectory(String userId) async {
    final support = await _resolveSupportDirectory();
    return Directory(
      p.join(support.path, 'craft_takes', safeComponent(userId)),
    );
  }

  Future<String> retainedTakePath(
    String entryId, {
    required String userId,
  }) async {
    final dir = await userTakesDirectory(userId);
    return p.join(dir.path, 'craft_echo_${safeComponent(entryId)}.wav');
  }

  /// Copies [tempPath] into the retained location for [entryId] via a staged
  /// `.part` file, so a failed copy never damages the previous take.
  Future<String?> retainEchoTake(
    String entryId,
    String tempPath, {
    required String userId,
  }) async {
    if (scope.readCurrentUserId() != userId) return null;
    String? stagedPath;
    try {
      final destPath = await retainedTakePath(entryId, userId: userId);
      stagedPath = '$destPath.part';
      final staged = File(stagedPath);
      await staged.parent.create(recursive: true);
      await File(tempPath).copy(staged.path);
      if (!scope.isMounted() || scope.readCurrentUserId() != userId) {
        await deleteFileIfExists(stagedPath, log: _takeLog);
        return null;
      }
      final dest = File(destPath);
      if (await dest.exists()) await dest.delete();
      await staged.rename(destPath);
      return destPath;
    } on Object catch (e, st) {
      _takeLog.warning('retain Mini-Echo take failed: $e', e, st);
      await deleteFileIfExists(stagedPath, log: _takeLog);
      return null;
    }
  }

  /// Deletes the retained take for a tombstone-finalized [entryId].
  Future<void> deleteRetainedTakeFile(String entryId) async {
    try {
      final pending = _pendingDeletedTakePaths.remove(entryId);
      final recordedPath = pending?.takePath;
      if (recordedPath != null && recordedPath.isNotEmpty) {
        await deleteFileIfExists(recordedPath, log: _takeLog);
        return;
      }
      final ownerUserId = pending?.userId ?? scope.readCurrentUserId();
      if (ownerUserId == null) return;
      await deleteFileIfExists(
        await retainedTakePath(entryId, userId: ownerUserId),
        log: _takeLog,
      );
    } on Object catch (e, st) {
      _takeLog.warning('delete retained Mini-Echo take failed: $e', e, st);
    }
  }

  /// Deletes [entry]'s retained take, preferring the stored path and falling
  /// back to the live in-memory [feedbackTakePath].
  Future<void> deleteRetainedTake(
    CraftEntryModel entry, {
    String? feedbackTakePath,
  }) async {
    final path = entry.lastTakePath ?? feedbackTakePath;
    if (path == null || path.isEmpty) return;
    await deleteFileIfExists(path, log: _takeLog);
  }

  /// Deletes take files in the current user's directory that no live row (or
  /// pending tombstone) references.
  Future<void> sweepOrphanedTakes() async {
    final userId = scope.readCurrentUserId();
    if (userId == null || !scope.isMounted()) return;
    final db = scope.readDatabase();
    try {
      await scope.recoverPendingTombstones(userId, db);
      if (!scope.isMounted() || scope.readCurrentUserId() != userId) return;
      final dir = await userTakesDirectory(userId);
      if (!await dir.exists()) return;
      final referenced = <String>{
        for (final path in await db.craftEntryDao.listTakePaths())
          p.basename(path),
        for (final entry in _pendingDeletedTakePaths.entries)
          if (scope.hasPendingTombstoneTimer(entry.key) &&
              entry.value.userId == userId &&
              entry.value.takePath != null &&
              entry.value.takePath!.isNotEmpty)
            p.basename(entry.value.takePath!),
      };
      if (!scope.isMounted() || scope.readCurrentUserId() != userId) return;
      await for (final entity in dir.list()) {
        if (!scope.isMounted() || scope.readCurrentUserId() != userId) return;
        if (entity is! File) continue;
        final name = p.basename(entity.path);
        final isTake = name.endsWith('.wav') || name.endsWith('.wav.part');
        if (isTake && !referenced.contains(name)) {
          await deleteFileIfExists(entity.path, log: _takeLog);
        }
      }
    } on Object catch (e, st) {
      _takeLog.fine('sweep orphaned Mini-Echo takes failed: $e', e, st);
    }
  }
}
