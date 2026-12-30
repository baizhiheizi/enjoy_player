/// Disk cache and `audioplayers` playback engine for Craft 2.0 MP3 clips.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:enjoy_player/data/api/api_client_provider.dart';
import 'package:enjoy_player/data/files/app_directories.dart';
import 'package:enjoy_player/data/files/bounded_disk_cache.dart';
import 'package:enjoy_player/features/auth/application/account_session_provider.dart';
import 'package:enjoy_player/features/craft/application/craft_preview_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

abstract interface class CraftCardAudioEngine {
  Future<void> playFile(String path);
  Future<void> pause();
  Future<void> resume();
  Future<void> seek(Duration position);
  Future<void> stop();
  Stream<void> get onComplete;
  FutureOr<void> dispose();
}

typedef CraftCacheDirResolver = Future<Directory> Function();

const int kCraftAudioCacheMaxBytes = 100 * 1024 * 1024;
const Duration kCraftAudioCacheMaxAge = Duration(days: 30);

final class CraftAudioCache {
  CraftAudioCache({
    required this.httpClient,
    CraftCacheDirResolver? resolveCacheDir,
    int maxBytes = kCraftAudioCacheMaxBytes,
    Duration maxAge = kCraftAudioCacheMaxAge,
    DateTime Function()? clock,
  }) : _resolveCacheDir = resolveCacheDir ?? _defaultCacheDir,
       _clock = clock ?? DateTime.now {
    _diskCache = BoundedDiskCache(
      resolveDir: _resolveCacheDir,
      maxBytes: maxBytes,
      maxAge: maxAge,
      clock: _clock,
    );
  }

  final http.Client httpClient;
  final CraftCacheDirResolver _resolveCacheDir;
  final DateTime Function() _clock;
  late final BoundedDiskCache _diskCache;
  final Map<String, Future<File>> _inFlight = <String, Future<File>>{};

  static Future<Directory> _defaultCacheDir() async {
    final cache = await cachedApplicationCacheDirectory();
    final dir = Directory(p.join(cache.path, 'craft_cache'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  String keyForUrl(String url) => sha256.convert(utf8.encode(url)).toString();

  Future<File> _fileForUrl(String url) async {
    final dir = await _resolveCacheDir();
    if (!await dir.exists()) await dir.create(recursive: true);
    return File(p.join(dir.path, '${keyForUrl(url)}.mp3'));
  }

  Future<File> getOrDownload(String url) async {
    final pending = _inFlight[url];
    if (pending != null) return pending;
    final started = _downloadToCache(url);
    _inFlight[url] = started;
    try {
      return await started;
    } finally {
      _inFlight.remove(url)?.ignore();
    }
  }

  Future<void> clear() => _diskCache.clear();

  Future<void> prune() => _diskCache.prune();

  Future<File> _downloadToCache(String url) async {
    final file = await _fileForUrl(url);
    if (await file.exists() && await file.length() > 0) {
      await _diskCache.touch(file);
      return file;
    }
    final response = await httpClient.get(Uri.parse(url));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw HttpException(
        'Craft audio fetch failed: HTTP ${response.statusCode}',
        uri: Uri.tryParse(url),
      );
    }
    final bytes = response.bodyBytes;
    if (bytes.isEmpty) {
      throw const FormatException('Empty audio response');
    }
    final partial = File('${file.path}.part');
    try {
      await partial.writeAsBytes(bytes, flush: true);
      if (await file.exists()) await file.delete();
      await partial.rename(file.path);
      await _diskCache.touch(file);
    } on Object {
      if (await partial.exists()) await partial.delete();
      rethrow;
    }
    await _diskCache.prune();
    return file;
  }
}

final craftAudioCacheProvider = Provider<CraftAudioCache>((ref) {
  final cache = CraftAudioCache(httpClient: ref.watch(httpClientProvider));
  ref.listen(accountSessionCtrlProvider, (prev, next) {
    if (prev?.userId != null && next.userId != prev?.userId) {
      unawaited(cache.clear());
    }
  });
  return cache;
});

final craftCardAudioEngineFactoryProvider =
    Provider<CraftCardAudioEngine Function()>(
      (ref) => CraftPreviewController.new,
    );
