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

/// Sanitizes an account scope identifier for safe use as a subdirectory name.
String sanitizeCacheScope(String scope) =>
    scope.replaceAll(_invalidScopeChars, '_');

/// Removes all files and subdirectories inside [dir] without failing on
/// missing directories or individual delete errors.
Future<void> clearDirectoryContents(Directory dir) async {
  try {
    if (!await dir.exists()) return;
    await for (final entity in dir.list(followLinks: false)) {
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

/// Wipes the default on-disk Craft and Speech DNA audio cache directories even
/// when the lazy cache providers have never been instantiated.
Future<void> clearDefaultAccountAudioCaches() async {
  try {
    final cache = await cachedApplicationCacheDirectory();
    await clearDirectoryContents(
      Directory(p.join(cache.path, kCraftAudioCacheDirName)),
    );
    await clearDirectoryContents(
      Directory(p.join(cache.path, kSpeechDnaAudioCacheDirName)),
    );
  } on Object catch (e, st) {
    _log.fine('failed to clear default account audio caches', e, st);
  }
}

/// Manages LRU byte-cap eviction, max-age expiry, access-time touching,
/// oversized ephemeral playback files, and full clearing for a cache root.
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

  /// Writes bytes that exceed [maxBytes] to a single rolling ephemeral file
  /// under `<dir>/oversized/` so playback never receives a path deleted by
  /// [prune], while [clear] removes it on sign-out.
  Future<File> writeOversizedTemp(
    Directory rootDir,
    Uint8List bytes,
    String extension,
  ) async {
    final oversizedDir = Directory(
      p.join(rootDir.path, kOversizedCacheDirName),
    );
    await clearDirectoryContents(oversizedDir);
    if (!await oversizedDir.exists()) {
      await oversizedDir.create(recursive: true);
    }
    final file = File(p.join(oversizedDir.path, '${_uuid.v4()}$extension'));
    final partial = File('${file.path}.part');
    try {
      await partial.writeAsBytes(bytes, flush: true);
      await partial.rename(file.path);
    } on Object {
      if (await partial.exists()) await partial.delete();
      rethrow;
    }
    return file;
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
      await clearDirectoryContents(dir);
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
