/// Disk cache and `audioplayers` playback engine for Craft 2.0 MP3 clips.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:enjoy_player/data/api/api_client_provider.dart';
import 'package:enjoy_player/features/craft/application/craft_preview_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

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

final class CraftAudioCache {
  CraftAudioCache({
    required this.httpClient,
    CraftCacheDirResolver? resolveCacheDir,
  }) : _resolveCacheDir = resolveCacheDir ?? _defaultCacheDir;

  final http.Client httpClient;
  final CraftCacheDirResolver _resolveCacheDir;
  final Map<String, Future<File>> _inFlight = <String, Future<File>>{};

  static Future<Directory> _defaultCacheDir() async {
    final support = await getApplicationSupportDirectory();
    final dir = Directory(p.join(support.path, 'craft_cache'));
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

  Future<File> _downloadToCache(String url) async {
    final file = await _fileForUrl(url);
    if (await file.exists() && await file.length() > 0) {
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
    } on Object {
      if (await partial.exists()) await partial.delete();
      rethrow;
    }
    return file;
  }
}

final craftAudioCacheProvider = Provider<CraftAudioCache>((ref) {
  return CraftAudioCache(httpClient: ref.watch(httpClientProvider));
});

final craftCardAudioEngineFactoryProvider =
    Provider<CraftCardAudioEngine Function()>(
      (ref) => CraftPreviewController.new,
    );
