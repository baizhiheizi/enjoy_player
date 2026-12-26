/// Retained Mini-Echo take file store: per-user take paths, atomic `.part`
/// copy, pending-delete tracking, and orphan cleanup.
library;

import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/utils/file_cleanup.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/features/craft/application/craft_session_env.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';

final _takeLog = logNamed('craft.takes');
final RegExp _unsafePathCharPattern = RegExp(r'[^A-Za-z0-9_-]');

typedef CraftCapturedEchoTake = ({
  String wavPath,
  String originatingUserId,
  CraftVariant referenceVariant,
  String referenceText,
});

final class CraftMiniEchoTakeStore {
  CraftMiniEchoTakeStore({
    required this.env,
    required this._readKnownEntry,
    required this._hasPendingTombstoneTimer,
    required this._recoverPendingTombstones,
    Future<Directory> Function()? resolveSupportDirectory,
  }) : _resolveSupportDirectory =
           resolveSupportDirectory ?? getApplicationSupportDirectory;

  final CraftSessionEnv env;
  final CraftEntryModel? Function(String entryId) _readKnownEntry;
  final bool Function(String entryId) _hasPendingTombstoneTimer;
  final Future<void> Function(String userId, AppDatabase db)
  _recoverPendingTombstones;
  final Future<Directory> Function() _resolveSupportDirectory;

  final Map<String, ({String? userId, String? takePath})>
  _pendingDeletedTakePaths = {};
  final Map<String, String> _liveTakePathByEntry = {};

  static String safeComponent(String value) {
    final sanitized = value.replaceAll(_unsafePathCharPattern, '_');
    return sanitized.isEmpty ? 'entry' : sanitized;
  }

  String? liveTakePathFor(String entryId) => _liveTakePathByEntry[entryId];

  String? takePathFor(CraftEntryModel entry) {
    final live = _liveTakePathByEntry[entry.id];
    if (live != null && live.isNotEmpty) return live;
    final direct = entry.lastTakePath;
    if (direct != null && direct.isNotEmpty) return direct;
    final known = _readKnownEntry(entry.id)?.lastTakePath;
    return (known != null && known.isNotEmpty) ? known : null;
  }

  void clearLiveTakes() {
    _liveTakePathByEntry.clear();
  }

  void recordPendingDelete(String entryId, {String? userId, String? takePath}) {
    _liveTakePathByEntry.remove(entryId);
    _pendingDeletedTakePaths[entryId] = (userId: userId, takePath: takePath);
  }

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
    final currentSession = env.guard(userId);
    if (!currentSession()) return null;
    String? stagedPath;
    try {
      final destPath = await retainedTakePath(entryId, userId: userId);
      stagedPath = '$destPath.part';
      final staged = File(stagedPath);
      await staged.parent.create(recursive: true);
      await File(tempPath).copy(staged.path);
      if (!currentSession()) {
        await deleteFileIfExists(stagedPath, log: _takeLog);
        return null;
      }
      final dest = File(destPath);
      if (await dest.exists()) await dest.delete();
      await staged.rename(destPath);
      _liveTakePathByEntry[entryId] = destPath;
      return destPath;
    } on Object catch (e, st) {
      _takeLog.warning('retain Mini-Echo take failed: $e', e, st);
      await deleteFileIfExists(stagedPath, log: _takeLog);
      return null;
    }
  }

  Future<void> deleteRetainedTakeFile(String entryId) async {
    try {
      _liveTakePathByEntry.remove(entryId);
      final pending = _pendingDeletedTakePaths.remove(entryId);
      final recordedPath = pending?.takePath;
      if (recordedPath != null && recordedPath.isNotEmpty) {
        await deleteFileIfExists(recordedPath, log: _takeLog);
        return;
      }
      final ownerUserId = pending?.userId ?? env.currentUserId;
      if (ownerUserId == null) return;
      await deleteFileIfExists(
        await retainedTakePath(entryId, userId: ownerUserId),
        log: _takeLog,
      );
    } on Object catch (e, st) {
      _takeLog.warning('delete retained Mini-Echo take failed: $e', e, st);
    }
  }

  Future<void> deleteRetainedTake(
    CraftEntryModel entry, {
    String? feedbackTakePath,
  }) async {
    _liveTakePathByEntry.remove(entry.id);
    final path = entry.lastTakePath ?? feedbackTakePath;
    if (path == null || path.isEmpty) return;
    await deleteFileIfExists(path, log: _takeLog);
  }

  Future<void> sweepOrphanedTakes() async {
    final userId = env.currentUserId;
    final currentSession = env.guard(userId);
    if (userId == null || !env.isMounted) return;
    final db = env.readDatabase();
    try {
      await _recoverPendingTombstones(userId, db);
      if (!currentSession()) return;
      final dir = await userTakesDirectory(userId);
      if (!await dir.exists()) return;
      final referenced = <String>{
        for (final path in await db.craftEntryDao.listTakePaths())
          p.basename(path),
        for (final entry in _pendingDeletedTakePaths.entries)
          if (_hasPendingTombstoneTimer(entry.key) &&
              entry.value.userId == userId &&
              entry.value.takePath != null &&
              entry.value.takePath!.isNotEmpty)
            p.basename(entry.value.takePath!),
      };
      if (!currentSession()) return;
      await for (final entity in dir.list()) {
        if (!currentSession()) return;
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

  void dispose() {
    _liveTakePathByEntry.clear();
  }
}
