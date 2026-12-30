/// Remote recording replay backed by the shared [RecordingPreviewPlayback].
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

import 'package:enjoy_player/core/audio/recording_preview_player.dart';
import 'package:enjoy_player/core/audio/recording_preview_player_provider.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/data/api/api_client_provider.dart';
import 'package:enjoy_player/data/files/app_directories.dart';
import 'package:enjoy_player/data/files/bounded_disk_cache.dart';
import 'package:enjoy_player/features/auth/application/account_session_provider.dart';

final _log = logNamed('speechDna.audio');

typedef SpeechDnaCacheDirResolver = Future<Directory> Function();

const Set<String> _kKnownAudioExtensions = {
  '.wav',
  '.mp3',
  '.m4a',
  '.aac',
  '.ogg',
  '.webm',
  '.flac',
  '.mp4',
};

const int kSpeechDnaAudioCacheMaxBytes = 50 * 1024 * 1024;
const Duration kSpeechDnaAudioCacheMaxAge = Duration(days: 14);

final class SpeechDnaAudioCache {
  SpeechDnaAudioCache({
    required this.httpClient,
    SpeechDnaCacheDirResolver? resolveCacheDir,
    int maxBytes = kSpeechDnaAudioCacheMaxBytes,
    Duration maxAge = kSpeechDnaAudioCacheMaxAge,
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
  final SpeechDnaCacheDirResolver _resolveCacheDir;
  final DateTime Function() _clock;
  late final BoundedDiskCache _diskCache;
  final Map<String, Future<File>> _inFlight = <String, Future<File>>{};

  static Future<Directory> _defaultCacheDir() async {
    final cache = await cachedApplicationCacheDirectory();
    final dir = Directory(p.join(cache.path, 'speech_dna_audio'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<void> clear() => _diskCache.clear();

  Future<void> prune() => _diskCache.prune();

  String _extensionForUrl(String url) {
    final ext = p.extension(Uri.tryParse(url)?.path ?? '').toLowerCase();
    return _kKnownAudioExtensions.contains(ext) ? ext : '.wav';
  }

  String keyForUrl(String url) => sha256.convert(utf8.encode(url)).toString();

  Future<File> resolvePlayableFile(String url) async {
    final trimmed = url.trim();
    final uri = Uri.tryParse(trimmed);
    if (uri == null) {
      throw FormatException('Invalid recording URL: $url');
    }
    if (uri.scheme == 'file') {
      final local = File.fromUri(uri);
      if (!await local.exists()) {
        throw StateError('Recording file missing: ${local.path}');
      }
      return local;
    }
    if (uri.scheme.isEmpty && !trimmed.startsWith('//')) {
      final local = File(trimmed);
      if (!await local.exists()) {
        throw StateError('Recording file missing: $trimmed');
      }
      return local;
    }
    final pending = _inFlight[trimmed];
    if (pending != null) return pending;
    final started = _downloadToCache(trimmed, uri);
    _inFlight[trimmed] = started;
    try {
      return await started;
    } finally {
      _inFlight.remove(trimmed)?.ignore();
    }
  }

  Future<File> _downloadToCache(String url, Uri uri) async {
    final dir = await _resolveCacheDir();
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    final file = File(
      p.join(dir.path, '${keyForUrl(url)}${_extensionForUrl(url)}'),
    );
    if (await file.exists() && await file.length() > 0) {
      await _diskCache.touch(file);
      return file;
    }
    final response = await httpClient.get(uri);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw HttpException(
        'Recording fetch failed: HTTP ${response.statusCode}',
        uri: uri,
      );
    }
    final bytes = response.bodyBytes;
    if (bytes.isEmpty) {
      throw const FormatException('Empty recording response');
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

final speechDnaAudioCacheProvider = Provider<SpeechDnaAudioCache>((ref) {
  final cache = SpeechDnaAudioCache(httpClient: ref.watch(httpClientProvider));
  ref.listen(accountSessionCtrlProvider, (prev, next) {
    if (prev?.userId != null && next.userId != prev?.userId) {
      unawaited(cache.clear());
    }
  });
  return cache;
});

final class SpeechDnaAudioPreviewState {
  const SpeechDnaAudioPreviewState({
    this.activeUrl,
    this.loadingUrl,
    this.playing = false,
    this.failedUrl,
  });

  final String? activeUrl;
  final String? loadingUrl;
  final bool playing;
  final String? failedUrl;

  bool isPlayingUrl(String url) => playing && activeUrl == url;
  bool isLoadingUrl(String url) => loadingUrl == url;
  bool hasErrorFor(String url) => failedUrl == url;
}

class SpeechDnaAudioPreviewController
    extends Notifier<SpeechDnaAudioPreviewState> {
  StreamSubscription<bool>? _playingSub;
  RecordingPreviewPlayback? _boundPlayer;
  String? _activeUrl;
  int _generation = 0;

  @override
  SpeechDnaAudioPreviewState build() {
    ref.onDispose(() {
      _generation++;
      unawaited(_playingSub?.cancel());
      _playingSub = null;
      final player = _boundPlayer;
      final active = _activeUrl;
      _boundPlayer = null;
      _activeUrl = null;
      if (active != null && player != null) {
        unawaited(player.stop());
      }
    });
    return const SpeechDnaAudioPreviewState();
  }

  RecordingPreviewPlayback _ensurePlayer() {
    final player = ref.read(recordingPreviewPlayerProvider);
    if (!identical(_boundPlayer, player)) {
      unawaited(_playingSub?.cancel());
      _boundPlayer = player;
      _playingSub = player.playing.listen((isPlaying) {
        if (!ref.mounted) return;
        final active = _activeUrl;
        if (active == null || state.playing == isPlaying) return;
        state = SpeechDnaAudioPreviewState(
          activeUrl: active,
          playing: isPlaying,
        );
      });
    }
    return player;
  }

  Future<void> toggle(String url) async {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return;
    final player = _ensurePlayer();
    if (state.isPlayingUrl(trimmed)) {
      _generation++;
      await player.stop();
      if (!ref.mounted) return;
      _activeUrl = null;
      state = const SpeechDnaAudioPreviewState();
      return;
    }

    final gen = ++_generation;
    _activeUrl = null;
    state = SpeechDnaAudioPreviewState(loadingUrl: trimmed);
    try {
      final file = await ref
          .read(speechDnaAudioCacheProvider)
          .resolvePlayableFile(trimmed);
      if (gen != _generation || !ref.mounted) return;
      await player.playOrPauseTake(file.path);
      if (gen != _generation || !ref.mounted) return;
      _activeUrl = trimmed;
      state = SpeechDnaAudioPreviewState(activeUrl: trimmed, playing: true);
    } on Object catch (e, st) {
      _log.warning('speech dna recording preview failed: $e', e, st);
      if (gen != _generation || !ref.mounted) return;
      _activeUrl = null;
      state = SpeechDnaAudioPreviewState(failedUrl: trimmed);
    }
  }

  Future<void> stop() async {
    _generation++;
    final player = _boundPlayer;
    _activeUrl = null;
    if (player != null) {
      await player.stop();
    }
    if (!ref.mounted) return;
    state = const SpeechDnaAudioPreviewState();
  }
}

final speechDnaAudioPreviewProvider =
    NotifierProvider<
      SpeechDnaAudioPreviewController,
      SpeechDnaAudioPreviewState
    >(SpeechDnaAudioPreviewController.new);
