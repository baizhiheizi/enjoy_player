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
    String? accountScope,
  }) : _resolveCacheDir = resolveCacheDir ?? _defaultCacheDir,
       _clock = clock ?? DateTime.now {
    _accountScope = accountScope;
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
  String? _accountScope;
  int _sessionGeneration = 0;

  static Future<Directory> _defaultCacheDir() async {
    final cache = await cachedApplicationCacheDirectory();
    final dir = Directory(p.join(cache.path, kCraftAudioCacheDirName));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  void setAccountScope(String? userId) {
    if (_accountScope == userId) return;
    _accountScope = userId;
    _sessionGeneration++;
    _inFlight.clear();
  }

  String keyForUrl(String url) => sha256.convert(utf8.encode(url)).toString();

  Future<Directory> _scopedDirFor(String? scope) async {
    final root = await _resolveCacheDir();
    final dir = (scope != null && scope.isNotEmpty)
        ? Directory(p.join(root.path, sanitizeCacheScope(scope)))
        : root;
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  Future<File> getOrDownload(String url) async {
    final gen = _sessionGeneration;
    final scope = _accountScope;
    final flightKey = '$gen|${scope ?? ''}|$url';
    final pending = _inFlight[flightKey];
    if (pending != null) return pending;
    final started = _downloadToCache(url, gen: gen, scope: scope);
    _inFlight[flightKey] = started;
    try {
      return await started;
    } finally {
      _inFlight.remove(flightKey)?.ignore();
    }
  }

  bool _isStale(int gen, String? scope) =>
      gen != _sessionGeneration || scope != _accountScope;

  Future<void> clear() {
    _sessionGeneration++;
    _inFlight.clear();
    return _diskCache.clear();
  }

  Future<void> prune() => _diskCache.prune();

  Future<File> _downloadToCache(
    String url, {
    required int gen,
    required String? scope,
  }) async {
    final root = await _resolveCacheDir();
    final dir = await _scopedDirFor(scope);
    if (_isStale(gen, scope)) {
      throw StateError('Craft audio cache session changed');
    }
    final file = File(p.join(dir.path, '${keyForUrl(url)}.mp3'));
    if (await file.exists() && await file.length() > 0) {
      await _diskCache.touch(file);
      return file;
    }
    final response = await httpClient.get(Uri.parse(url));
    if (_isStale(gen, scope)) {
      throw StateError('Craft audio cache session changed');
    }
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
    if (_diskCache.maxBytes > 0 && bytes.length > _diskCache.maxBytes) {
      final tempFile = await _diskCache.writeOversizedTemp(root, bytes, '.mp3');
      if (_isStale(gen, scope)) {
        if (await tempFile.exists()) await tempFile.delete();
        throw StateError('Craft audio cache session changed');
      }
      return tempFile;
    }
    final partial = File('${file.path}.part');
    try {
      await partial.writeAsBytes(bytes, flush: true);
      if (_isStale(gen, scope)) {
        if (await partial.exists()) await partial.delete();
        throw StateError('Craft audio cache session changed');
      }
      if (await file.exists()) await file.delete();
      await partial.rename(file.path);
      if (_isStale(gen, scope)) {
        if (await file.exists()) await file.delete();
        throw StateError('Craft audio cache session changed');
      }
      await _diskCache.touch(file);
    } on Object {
      if (await partial.exists()) await partial.delete();
      rethrow;
    }
    await _diskCache.prune(targetDir: dir);
    if (_isStale(gen, scope)) {
      if (await file.exists()) await file.delete();
      throw StateError('Craft audio cache session changed');
    }
    return file;
  }
}

final craftAudioCacheProvider = Provider<CraftAudioCache>((ref) {
  final cache = CraftAudioCache(
    httpClient: ref.watch(httpClientProvider),
    accountScope: ref.read(accountSessionCtrlProvider).userId,
  );
  ref.listen(accountSessionCtrlProvider, (prev, next) {
    final changed = next.userId != prev?.userId;
    cache.setAccountScope(next.userId);
    if (prev?.userId != null && changed) {
      unawaited(cache.clear());
    }
  });
  return cache;
});

final craftCardAudioEngineFactoryProvider =
    Provider<CraftCardAudioEngine Function()>(
      (ref) => CraftPreviewController.new,
    );
