/// Disk cache and `audioplayers` playback engine for Craft 2.0 MP3 clips.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/data/api/api_client_provider.dart';
import 'package:enjoy_player/features/craft/application/craft_preview_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

final _log = logNamed('craft.audioCache');

abstract interface class CraftCardAudioEngine {
  Future<void> playFile(String path);
  Future<void> playBytes(Uint8List bytes);
  Future<void> stop();
  Stream<void> get onComplete;
  FutureOr<void> dispose();
}

final class FakeCraftCardAudioEngine implements CraftCardAudioEngine {
  final _complete = StreamController<void>.broadcast();
  final List<String> playedPaths = <String>[];
  final List<int> playedBytesLengths = <int>[];
  int stopCount = 0;
  bool disposed = false;

  @override
  Stream<void> get onComplete => _complete.stream;

  @override
  Future<void> playFile(String path) async {
    playedPaths.add(path);
  }

  @override
  Future<void> playBytes(Uint8List bytes) async {
    playedBytesLengths.add(bytes.length);
  }

  @override
  Future<void> stop() async {
    stopCount++;
  }

  void emitComplete() {
    if (!_complete.isClosed) _complete.add(null);
  }

  @override
  Future<void> dispose() async {
    disposed = true;
    await _complete.close();
  }
}

typedef CraftCacheDirResolver = Future<Directory> Function();

final class CraftAudioCache {
  CraftAudioCache({
    required this.httpClient,
    CraftCacheDirResolver? resolveCacheDir,
  }) : _resolveCacheDir = resolveCacheDir ?? _defaultCacheDir;

  final http.Client httpClient;
  final CraftCacheDirResolver _resolveCacheDir;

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

  Future<Uint8List?> readCachedBytes(String url) async {
    try {
      final file = await _fileForUrl(url);
      if (await file.exists()) {
        final bytes = await file.readAsBytes();
        if (bytes.isNotEmpty) return bytes;
      }
    } on Object catch (e, st) {
      _log.fine('craft_cache read failed: $e', e, st);
    }
    return null;
  }

  Future<File> getOrDownload(String url) async {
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
    await file.writeAsBytes(bytes, flush: true);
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
