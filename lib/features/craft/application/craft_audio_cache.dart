/// Disk cache and `audioplayers` playback engine for Craft 2.0 MP3 clips.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:enjoy_player/data/api/api_client_provider.dart';
import 'package:enjoy_player/features/craft/application/craft_preview_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

abstract interface class CraftCardAudioEngine {
  Future<void> playFile(String path);
  Future<void> playBytes(Uint8List bytes);
  Future<void> pause();
  Future<void> resume();
  Future<void> seek(Duration position);
  Future<void> stop();
  Stream<void> get onComplete;
  FutureOr<void> dispose();
}

final class FakeCraftCardAudioEngine implements CraftCardAudioEngine {
  final _complete = StreamController<void>.broadcast();
  final _played = StreamController<String>.broadcast();
  final List<String> playedPaths = <String>[];
  final List<int> playedBytesLengths = <int>[];
  final List<Duration> seekPositions = <Duration>[];
  int pauseCount = 0;
  int resumeCount = 0;
  int stopCount = 0;
  bool isPlaying = false;
  bool isPaused = false;
  Duration position = Duration.zero;
  bool disposed = false;

  @override
  Stream<void> get onComplete => _complete.stream;

  Stream<String> get played => _played.stream;

  @override
  Future<void> playFile(String path) async {
    isPlaying = true;
    isPaused = false;
    position = Duration.zero;
    playedPaths.add(path);
    if (!_played.isClosed) _played.add(path);
  }

  @override
  Future<void> playBytes(Uint8List bytes) async {
    isPlaying = true;
    isPaused = false;
    position = Duration.zero;
    playedBytesLengths.add(bytes.length);
  }

  @override
  Future<void> pause() async {
    pauseCount++;
    if (isPlaying) {
      isPlaying = false;
      isPaused = true;
    }
  }

  @override
  Future<void> resume() async {
    resumeCount++;
    if (isPaused) {
      isPaused = false;
      isPlaying = true;
    }
  }

  @override
  Future<void> seek(Duration position) async {
    seekPositions.add(position);
    this.position = position;
  }

  @override
  Future<void> stop() async {
    stopCount++;
    isPlaying = false;
    isPaused = false;
    position = Duration.zero;
  }

  void emitComplete() {
    isPlaying = false;
    isPaused = false;
    position = Duration.zero;
    if (!_complete.isClosed) _complete.add(null);
  }

  @override
  Future<void> dispose() async {
    disposed = true;
    await _complete.close();
    await _played.close();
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
