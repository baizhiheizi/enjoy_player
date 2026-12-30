/// Bounded LRU and age-based eviction for on-disk media caches.
library;

import 'dart:io';

import 'package:enjoy_player/core/logging/log.dart';

final _log = logNamed('data.bounded_disk_cache');

/// Manages LRU byte-cap eviction, max-age expiry, access-time touching, and
/// full clearing for a single cache directory.
final class BoundedDiskCache {
  BoundedDiskCache({
    required this.resolveDir,
    required this.maxBytes,
    required this.maxAge,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final Future<Directory> Function() resolveDir;
  final int maxBytes;
  final Duration maxAge;
  final DateTime Function() _clock;
  Future<void>? _pruneInFlight;

  Future<void> touch(File file) async {
    try {
      await file.setLastModified(_clock());
    } on Object catch (e, st) {
      _log.fine('cache touch failed for ${file.path}', e, st);
    }
  }

  Future<void> prune() {
    final pending = _pruneInFlight;
    if (pending != null) return pending;
    final run = _pruneOnce();
    _pruneInFlight = run;
    return run.whenComplete(() {
      if (identical(_pruneInFlight, run)) {
        _pruneInFlight = null;
      }
    });
  }

  Future<void> _pruneOnce() async {
    try {
      final dir = await resolveDir();
      if (!await dir.exists()) return;
      final now = _clock();
      final cutoff = maxAge > Duration.zero ? now.subtract(maxAge) : null;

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

  Future<void> clear() async {
    try {
      final dir = await resolveDir();
      if (!await dir.exists()) return;
      await for (final entity in dir.list(followLinks: false)) {
        if (entity is File) {
          await _deleteBestEffort(entity);
        }
      }
    } on Object catch (e, st) {
      _log.fine('disk cache clear failed', e, st);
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
