/// Bounded LRU and age-based eviction for on-disk media caches.
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/data/files/app_directories.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

final _log = logNamed('data.bounded_disk_cache');
final RegExp _invalidScopeChars = RegExp(r'[^a-zA-Z0-9_-]');
const Uuid _uuid = Uuid();

const String kCraftAudioCacheDirName = 'craft_cache';
const String kSpeechDnaAudioCacheDirName = 'speech_dna_audio';
const String kOversizedCacheDirName = 'oversized';

String? _activeDefaultCacheScope;
Future<void> _defaultPurgeQueue = Future<void>.value();

/// Sanitizes an account scope identifier for safe use as a subdirectory name.
String sanitizeCacheScope(String scope) =>
    scope.replaceAll(_invalidScopeChars, '_');

/// Records the currently signed-in account scope synchronously so an in-flight
/// cleanup from an earlier session never deletes the new account's directory.
void setActiveDefaultAudioCacheScope(String? userId) {
  _activeDefaultCacheScope = (userId != null && userId.isNotEmpty)
      ? sanitizeCacheScope(userId)
      : null;
}

/// Removes entries inside [dir] without failing on missing directories or
/// individual delete errors. When [shouldKeepEntry] returns `true` for an
/// entry's basename, that entry is left untouched.
Future<void> clearDirectoryContents(
  Directory dir, {
  bool Function(String entryName)? shouldKeepEntry,
  Future<void> Function(String entryName)? beforeDelete,
}) async {
  try {
    if (!await dir.exists()) return;
    await for (final entity in dir.list(followLinks: false)) {
      final name = p.basename(entity.path);
      if (shouldKeepEntry?.call(name) ?? false) continue;
      if (beforeDelete != null) {
        await beforeDelete(name);
        if (shouldKeepEntry?.call(name) ?? false) continue;
      }
      try {
        await entity.delete(recursive: true);
      } on Object catch (e, st) {
        _log.fine('failed to delete cache entry ${entity.path}', e, st);
      }
    }
  } on Object catch (e, st) {
    _log.fine('disk cache clear failed for ${dir.path}', e, st);
  }
}

/// Serialized wipe of default Craft and Speech DNA cache directories.
/// Skips [keepScope] and whichever scope is active via
/// [setActiveDefaultAudioCacheScope] at deletion time.
Future<void> clearDefaultAccountAudioCaches({
  String? keepScope,
  Future<void> Function(String entryName)? beforeDelete,
}) {
  final sanitizedKeep = (keepScope != null && keepScope.isNotEmpty)
      ? sanitizeCacheScope(keepScope)
      : null;
  bool shouldKeep(String name) =>
      (sanitizedKeep != null && name == sanitizedKeep) ||
      (_activeDefaultCacheScope != null && name == _activeDefaultCacheScope);

  final run = _defaultPurgeQueue.then((_) async {
    try {
      final cache = await cachedApplicationCacheDirectory();
      await clearDirectoryContents(
        Directory(p.join(cache.path, kCraftAudioCacheDirName)),
        shouldKeepEntry: shouldKeep,
        beforeDelete: beforeDelete,
      );
      await clearDirectoryContents(
        Directory(p.join(cache.path, kSpeechDnaAudioCacheDirName)),
        shouldKeepEntry: shouldKeep,
        beforeDelete: beforeDelete,
      );
    } on Object catch (e, st) {
      _log.fine('failed to clear default account audio caches', e, st);
    }
  });
  _defaultPurgeQueue = run;
  return run;
}

/// Deletes only [scope]'s subdirectory from default Craft and Speech DNA
/// caches without touching any other account's directory.
Future<void> clearDefaultAccountAudioCacheScope(String scope) {
  if (scope.isEmpty) return Future<void>.value();
  final safeScope = sanitizeCacheScope(scope);
  final run = _defaultPurgeQueue.then((_) async {
    try {
      if (_activeDefaultCacheScope == safeScope) return;
      final cache = await cachedApplicationCacheDirectory();
      for (final rootName in const [
        kCraftAudioCacheDirName,
        kSpeechDnaAudioCacheDirName,
      ]) {
        final scopedDir = Directory(p.join(cache.path, rootName, safeScope));
        if (await scopedDir.exists()) {
          await scopedDir.delete(recursive: true);
        }
      }
    } on Object catch (e, st) {
      _log.fine('failed to clear scoped account audio cache $safeScope', e, st);
    }
  });
  _defaultPurgeQueue = run;
  return run;
}

/// Manages LRU byte-cap eviction, max-age expiry, access-time touching,
/// unique oversized ephemeral playback files, and scoped clearing.
final class BoundedDiskCache {
  BoundedDiskCache({
    required this.resolveDir,
    required this.maxBytes,
    required this.maxAge,
    DateTime Function()? clock,
    this._onTouch,
  }) : _clock = clock ?? DateTime.now;

  final Future<Directory> Function() resolveDir;
  final int maxBytes;
  final Duration maxAge;
  final DateTime Function() _clock;
  final Future<void> Function(File file)? _onTouch;
  final Set<String> _activeOversizedPaths = <String>{};
  Future<void>? _pruneInFlight;

  Future<void> touch(File file) async {
    final override = _onTouch;
    if (override != null) {
      await override(file);
      return;
    }
    try {
      await file.setLastModified(_clock());
    } on Object catch (e, st) {
      _log.fine('cache touch failed for ${file.path}', e, st);
    }
  }

  /// Writes bytes that exceed [maxBytes] to a unique file under
  /// `<scopedDir>/oversized/` without disturbing concurrent oversized downloads
  /// or active playback files.
  Future<File> writeOversizedTemp(
    Directory scopedDir,
    Uint8List bytes,
    String extension,
  ) async {
    final oversizedDir = Directory(
      p.join(scopedDir.path, kOversizedCacheDirName),
    );
    if (!await oversizedDir.exists()) {
      await oversizedDir.create(recursive: true);
    }
    final file = File(p.join(oversizedDir.path, '${_uuid.v4()}$extension'));
    final partial = File('${file.path}.part');
    _activeOversizedPaths.add(file.path);
    try {
      await partial.writeAsBytes(bytes, flush: true);
      await partial.rename(file.path);
    } on Object {
      _activeOversizedPaths.remove(file.path);
      if (await partial.exists()) await partial.delete();
      rethrow;
    }
    return file;
  }

  /// Allows [prune] to reclaim an oversized temporary file once it expires.
  void releaseOversizedTemp(File file) {
    _activeOversizedPaths.remove(file.path);
  }

  Future<void> prune({Directory? targetDir}) {
    final pending = _pruneInFlight;
    if (pending != null) return pending;
    final run = _pruneOnce(targetDir: targetDir);
    _pruneInFlight = run;
    return run.whenComplete(() {
      if (identical(_pruneInFlight, run)) {
        _pruneInFlight = null;
      }
    });
  }

  Future<void> _pruneOnce({Directory? targetDir}) async {
    try {
      final dir = targetDir ?? await resolveDir();
      if (!await dir.exists()) return;
      final now = _clock();
      final cutoff = maxAge > Duration.zero ? now.subtract(maxAge) : null;

      await _pruneExpiredOversized(dir, cutoff);

      final live = <({File file, int size, DateTime modified})>[];
      var totalBytes = 0;

      await for (final entity in dir.list(followLinks: false)) {
        if (entity is! File) continue;
        final stat = await entity.stat();
        final isPart = entity.path.endsWith('.part');
        if (cutoff != null && stat.modified.isBefore(cutoff)) {
          await _deleteBestEffort(entity);
          continue;
        }
        if (isPart) continue;
        live.add((file: entity, size: stat.size, modified: stat.modified));
        totalBytes += stat.size;
      }

      if (maxBytes <= 0 || totalBytes <= maxBytes) return;

      live.sort((a, b) {
        final byTime = a.modified.compareTo(b.modified);
        if (byTime != 0) return byTime;
        return a.file.path.compareTo(b.file.path);
      });

      for (final entry in live) {
        if (totalBytes <= maxBytes) break;
        if (await _deleteBestEffort(entry.file)) {
          totalBytes -= entry.size;
        }
      }
    } on Object catch (e, st) {
      _log.fine('disk cache prune failed', e, st);
    }
  }

  Future<void> _pruneExpiredOversized(Directory dir, DateTime? cutoff) async {
    if (cutoff == null) return;
    final oversizedDir = Directory(p.join(dir.path, kOversizedCacheDirName));
    if (!await oversizedDir.exists()) return;
    await for (final entity in oversizedDir.list(followLinks: false)) {
      if (entity is! File) continue;
      if (_activeOversizedPaths.contains(entity.path)) continue;
      final stat = await entity.stat();
      if (stat.modified.isBefore(cutoff)) {
        await _deleteBestEffort(entity);
      }
    }
  }

  Future<void> clear({String? keepScope}) async {
    try {
      final dir = await resolveDir();
      final sanitizedKeep = (keepScope != null && keepScope.isNotEmpty)
          ? sanitizeCacheScope(keepScope)
          : null;
      await clearDirectoryContents(
        dir,
        shouldKeepEntry: sanitizedKeep == null
            ? null
            : (name) => name == sanitizedKeep,
      );
      if (sanitizedKeep == null) {
        _activeOversizedPaths.clear();
      } else {
        final keptPrefix = p.join(dir.path, sanitizedKeep);
        _activeOversizedPaths.removeWhere(
          (path) => !path.startsWith(keptPrefix),
        );
      }
    } on Object catch (e, st) {
      _log.fine('disk cache clear failed', e, st);
    }
  }

  /// Removes only [scope]'s subdirectory from this cache root.
  Future<void> clearScope(String scope) async {
    if (scope.isEmpty) return;
    try {
      final dir = await resolveDir();
      final safeScope = sanitizeCacheScope(scope);
      final scopedDir = Directory(p.join(dir.path, safeScope));
      if (await scopedDir.exists()) {
        await scopedDir.delete(recursive: true);
      }
      _activeOversizedPaths.removeWhere(
        (path) => path.startsWith(scopedDir.path),
      );
    } on Object catch (e, st) {
      _log.fine('disk cache scope clear failed for $scope', e, st);
    }
  }

  static Future<bool> _deleteBestEffort(File file) async {
    try {
      if (await file.exists()) {
        await file.delete();
      }
      return true;
    } on Object catch (e, st) {
      _log.fine('failed to delete cache file ${file.path}', e, st);
      return false;
    }
  }
}
