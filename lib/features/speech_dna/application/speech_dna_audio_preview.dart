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
    String? accountScope,
    Future<void> Function(File file)? onTouch,
  }) : _resolveCacheDir = resolveCacheDir ?? _defaultCacheDir,
       _clock = clock ?? DateTime.now {
    _accountScope = accountScope;
    _diskCache = BoundedDiskCache(
      resolveDir: _resolveCacheDir,
      maxBytes: maxBytes,
      maxAge: maxAge,
      clock: _clock,
      onTouch: onTouch,
    );
  }

  final http.Client httpClient;
  final SpeechDnaCacheDirResolver _resolveCacheDir;
  final DateTime Function() _clock;
  late final BoundedDiskCache _diskCache;
  final Map<String, Future<CachedFileLease>> _inFlight =
      <String, Future<CachedFileLease>>{};
  String? _accountScope;
  int _sessionGeneration = 0;

  static Future<Directory> _defaultCacheDir() async {
    final cache = await cachedApplicationCacheDirectory();
    final dir = Directory(p.join(cache.path, kSpeechDnaAudioCacheDirName));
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

  bool _isStale(int gen, String? scope) =>
      gen != _sessionGeneration || scope != _accountScope;

  Future<void> clear({String? keepScope}) {
    _sessionGeneration++;
    _inFlight.clear();
    return _diskCache.clear(keepScope: keepScope);
  }

  Future<void> clearScope(String scope) => _diskCache.clearScope(scope);

  Future<void> prune() => _diskCache.prune();

  String _extensionForUrl(String url) {
    final ext = p.extension(Uri.tryParse(url)?.path ?? '').toLowerCase();
    return _kKnownAudioExtensions.contains(ext) ? ext : '.wav';
  }

  String keyForUrl(String url) => sha256.convert(utf8.encode(url)).toString();

  Future<Directory> _scopedDirFor(String? scope) async {
    final root = await _resolveCacheDir();
    final dir = (scope != null && scope.isNotEmpty)
        ? Directory(p.join(root.path, sanitizeCacheScope(scope)))
        : root;
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  int get activeOversizedFileCount => _diskCache.activeOversizedFileCount;

  /// Resolves a playable file within [kSpeechDnaAudioCacheMaxBytes].
  /// Oversized responses throw [StateError]; use [acquirePlayableLease] when
  /// oversized playback is needed.
  Future<File> resolvePlayableFile(String url) async {
    final lease = await acquirePlayableLease(url, allowOversized: false);
    return lease.file;
  }

  Future<CachedFileLease> acquirePlayableLease(
    String url, {
    bool allowOversized = true,
  }) async {
    final gen = _sessionGeneration;
    final scope = _accountScope;
    await _diskCache.sweepAbandonedOversizedOnce();
    if (_isStale(gen, scope)) {
      throw StateError('Speech DNA audio cache session changed');
    }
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
      return CachedFileLease(local);
    }
    if (uri.scheme.isEmpty && !trimmed.startsWith('//')) {
      final local = File(trimmed);
      if (!await local.exists()) {
        throw StateError('Recording file missing: $trimmed');
      }
      return CachedFileLease(local);
    }
    final flightKey = '$gen|${scope ?? ''}|$allowOversized|$trimmed';
    final pending = _inFlight[flightKey];
    if (pending != null) return _diskCache.retainLease(await pending);
    final started = _downloadToCache(
      trimmed,
      uri,
      gen: gen,
      scope: scope,
      allowOversized: allowOversized,
    );
    _inFlight[flightKey] = started;
    try {
      return await started;
    } finally {
      _inFlight.remove(flightKey)?.ignore();
    }
  }

  Future<CachedFileLease> _downloadToCache(
    String url,
    Uri uri, {
    required int gen,
    required String? scope,
    required bool allowOversized,
  }) async {
    final dir = await _scopedDirFor(scope);
    if (_isStale(gen, scope)) {
      throw StateError('Speech DNA audio cache session changed');
    }
    final ext = _extensionForUrl(url);
    final file = File(p.join(dir.path, '${keyForUrl(url)}$ext'));
    if (await file.exists() && await file.length() > 0) {
      if (_isStale(gen, scope)) {
        throw StateError('Speech DNA audio cache session changed');
      }
      await _diskCache.touch(file);
      if (_isStale(gen, scope)) {
        throw StateError('Speech DNA audio cache session changed');
      }
      return CachedFileLease(file);
    }
    final response = await httpClient.get(uri);
    if (_isStale(gen, scope)) {
      throw StateError('Speech DNA audio cache session changed');
    }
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
    if (_diskCache.maxBytes > 0 && bytes.length > _diskCache.maxBytes) {
      if (!allowOversized) {
        throw StateError(
          'Speech DNA audio exceeds cache limit (${bytes.length} > ${_diskCache.maxBytes}); use acquirePlayableLease',
        );
      }
      final lease = await _diskCache.writeOversizedTemp(dir, bytes, ext);
      if (_isStale(gen, scope)) {
        await lease.release();
        throw StateError('Speech DNA audio cache session changed');
      }
      return lease;
    }
    final partial = File('${file.path}.part');
    try {
      await partial.writeAsBytes(bytes, flush: true);
      if (_isStale(gen, scope)) {
        if (await partial.exists()) await partial.delete();
        throw StateError('Speech DNA audio cache session changed');
      }
      if (await file.exists()) await file.delete();
      await partial.rename(file.path);
      if (_isStale(gen, scope)) {
        if (await file.exists()) await file.delete();
        throw StateError('Speech DNA audio cache session changed');
      }
      await _diskCache.touch(file);
      if (_isStale(gen, scope)) {
        if (await file.exists()) await file.delete();
        throw StateError('Speech DNA audio cache session changed');
      }
    } on Object {
      if (await partial.exists()) await partial.delete();
      rethrow;
    }
    await _diskCache.prune(targetDir: dir);
    if (_isStale(gen, scope)) {
      if (await file.exists()) await file.delete();
      throw StateError('Speech DNA audio cache session changed');
    }
    return CachedFileLease(file);
  }
}

final speechDnaAudioCacheProvider = Provider<SpeechDnaAudioCache>((ref) {
  final initialUserId = ref.read(accountSessionCtrlProvider).userId;
  setActiveDefaultAudioCacheScope(initialUserId);
  final cache = SpeechDnaAudioCache(
    httpClient: ref.watch(httpClientProvider),
    accountScope: initialUserId,
  );
  ref.listen(accountSessionCtrlProvider, (prev, next) {
    final prevUserId = prev?.userId;
    final nextUserId = next.userId;
    if (nextUserId == prevUserId) return;
    setActiveDefaultAudioCacheScope(nextUserId);
    cache.setAccountScope(nextUserId);
    if (prevUserId != null) {
      unawaited(cache.clearScope(prevUserId));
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
  CachedFileLease? _activeLease;
  String? _activeUrl;
  int _generation = 0;

  void _releaseActiveLease() {
    final lease = _activeLease;
    _activeLease = null;
    if (lease != null) {
      unawaited(lease.release());
    }
  }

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
        unawaited(player.stop().whenComplete(_releaseActiveLease));
      } else {
        _releaseActiveLease();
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
        if (!isPlaying) {
          _activeUrl = null;
          _releaseActiveLease();
        }
        state = isPlaying
            ? SpeechDnaAudioPreviewState(activeUrl: active, playing: true)
            : const SpeechDnaAudioPreviewState();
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
      _releaseActiveLease();
      if (!ref.mounted) return;
      _activeUrl = null;
      state = const SpeechDnaAudioPreviewState();
      return;
    }

    final gen = ++_generation;
    _activeUrl = null;
    _releaseActiveLease();
    state = SpeechDnaAudioPreviewState(loadingUrl: trimmed);
    CachedFileLease? lease;
    try {
      lease = await ref
          .read(speechDnaAudioCacheProvider)
          .acquirePlayableLease(trimmed);
      if (gen != _generation || !ref.mounted) {
        await lease.release();
        return;
      }
      await player.playOrPauseTake(lease.file.path);
      if (gen != _generation || !ref.mounted) {
        await player.stop();
        await lease.release();
        return;
      }
      _activeLease = lease;
      _activeUrl = trimmed;
      state = SpeechDnaAudioPreviewState(activeUrl: trimmed, playing: true);
    } on Object catch (e, st) {
      await lease?.release();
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
    _releaseActiveLease();
    if (!ref.mounted) return;
    state = const SpeechDnaAudioPreviewState();
  }
}

final speechDnaAudioPreviewProvider =
    NotifierProvider<
      SpeechDnaAudioPreviewController,
      SpeechDnaAudioPreviewState
    >(SpeechDnaAudioPreviewController.new);
