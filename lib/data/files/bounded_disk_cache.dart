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

final class SharedInFlightLease {
  SharedInFlightLease(this.future);

  final Future<CachedFileLease> future;
  int _waiters = 1;

  void addWaiter() => _waiters++;

  void dropWaiter() => _waiters--;

  bool get hasWaiters => _waiters > 0;
}

final class CachedFileLease {
  CachedFileLease(this.file, {this._onRelease});

  final File file;
  final Future<void> Function()? _onRelease;
  bool _released = false;

  Future<void> release() async {
    if (_released) return;
    _released = true;
    final cb = _onRelease;
    if (cb != null) {
      await cb();
    }
  }
}

/// Manages LRU byte-cap eviction, max-age expiry, access-time touching,
/// refcounted oversized ephemeral playback files, and scoped clearing.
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
  final Map<String, int> _activeOversizedCounts = <String, int>{};
  Future<void>? _sweepFuture;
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

  /// Removes unpinned files inside any `oversized/` subdirectory under the
  /// cache root once per cache instance; concurrent callers await the same
  /// in-flight sweep before writing any `.part` files.
  Future<void> sweepAbandonedOversizedOnce() =>
      _sweepFuture ??= sweepAbandonedOversized();

  /// Number of currently pinned oversized temp file handles (for testing).
  int get activeOversizedFileCount => _activeOversizedCounts.length;

  Future<void> sweepAbandonedOversized() async {
    try {
      final root = await resolveDir();
      if (!await root.exists()) return;
      await _sweepOversizedInDir(root);
      await for (final entity in root.list(followLinks: false)) {
        if (entity is Directory &&
            p.basename(entity.path) != kOversizedCacheDirName) {
          await _sweepOversizedInDir(entity);
        }
      }
    } on Object catch (e, st) {
      _log.fine('abandoned oversized sweep failed', e, st);
    }
  }

  Future<void> _sweepOversizedInDir(Directory dir) async {
    final oversizedDir = Directory(p.join(dir.path, kOversizedCacheDirName));
    if (!await oversizedDir.exists()) return;
    await for (final entity in oversizedDir.list(followLinks: false)) {
      if (entity is! File) continue;
      if ((_activeOversizedCounts[entity.path] ?? 0) > 0) continue;
      await _deleteBestEffort(entity);
    }
  }

  /// Writes bytes that exceed [maxBytes] to a unique refcounted file under
  /// `<scopedDir>/oversized/` without disturbing concurrent oversized downloads
  /// or active playback files.
  Future<CachedFileLease> writeOversizedTemp(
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
    _activeOversizedCounts[file.path] =
        (_activeOversizedCounts[file.path] ?? 0) + 1;
    try {
      await partial.writeAsBytes(bytes, flush: true);
      await partial.rename(file.path);
    } on Object {
      await releaseOversizedTemp(file, deleteWhenZero: false);
      if (await partial.exists()) await partial.delete();
      rethrow;
    }
    return CachedFileLease(file, onRelease: () => releaseOversizedTemp(file));
  }

  /// Returns an independent [CachedFileLease] sharing the active refcount of
  /// [existing] when it points at a tracked oversized temporary file.
  CachedFileLease retainLease(CachedFileLease existing) {
    final path = existing.file.path;
    final current = _activeOversizedCounts[path];
    if (current == null) {
      return CachedFileLease(existing.file);
    }
    _activeOversizedCounts[path] = current + 1;
    return CachedFileLease(
      existing.file,
      onRelease: () => releaseOversizedTemp(existing.file),
    );
  }

  /// Decrements the active refcount for [file] and deletes it once no lease
  /// remains active (when [deleteWhenZero] is true).
  Future<void> releaseOversizedTemp(
    File file, {
    bool deleteWhenZero = true,
  }) async {
    final current = _activeOversizedCounts[file.path];
    if (current == null) return;
    if (current > 1) {
      _activeOversizedCounts[file.path] = current - 1;
      return;
    }
    _activeOversizedCounts.remove(file.path);
    if (deleteWhenZero) {
      await _deleteBestEffort(file);
    }
  }

  /// Reports whether [lease] references a currently tracked oversized temp file.
  bool isOversizedLease(CachedFileLease lease) =>
      _activeOversizedCounts.containsKey(lease.file.path);

  /// Shares one in-flight download under [flightKey] across callers with
  /// differing [allowOversized] policies, retaining an independent handle per
  /// caller so a rejected bare-file caller cannot delete another caller's file.
  Future<CachedFileLease> acquireSharedLease({
    required Map<String, SharedInFlightLease> inFlight,
    required String flightKey,
    required Future<CachedFileLease> Function() start,
    required bool allowOversized,
    required String oversizedMessage,
  }) async {
    var flight = inFlight[flightKey];
    if (flight != null) {
      flight.addWaiter();
    } else {
      flight = SharedInFlightLease(start());
      inFlight[flightKey] = flight;
    }
    CachedFileLease? baseLease;
    try {
      baseLease = await flight.future;
      final retained = retainLease(baseLease);
      flight.dropWaiter();
      if (!flight.hasWaiters) {
        if (identical(inFlight[flightKey], flight)) {
          inFlight.remove(flightKey);
        }
        await baseLease.release();
      }
      if (!allowOversized && isOversizedLease(retained)) {
        await retained.release();
        throw StateError(oversizedMessage);
      }
      return retained;
    } on Object {
      if (baseLease == null) {
        flight.dropWaiter();
        if (!flight.hasWaiters && identical(inFlight[flightKey], flight)) {
          inFlight.remove(flightKey);
        }
      }
      rethrow;
    }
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
      if ((_activeOversizedCounts[entity.path] ?? 0) > 0) continue;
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
        _activeOversizedCounts.clear();
      } else {
        final keptPrefix = p.join(dir.path, sanitizedKeep);
        _activeOversizedCounts.removeWhere(
          (path, _) => !path.startsWith(keptPrefix),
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
      _activeOversizedCounts.removeWhere(
        (path, _) => path.startsWith(scopedDir.path),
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
