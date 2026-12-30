/// Thin playback engine for pronounce URLs backed by [RecordingPreviewTransport].
library;

import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

import 'package:enjoy_player/core/audio/audio_focus_coordinator.dart';
import 'package:enjoy_player/core/audio/recording_preview_player.dart';
import 'package:enjoy_player/core/logging/log.dart';

abstract interface class PronounceAudioEngine {
  /// Returns `true` when playback started, or `false` when focus was denied
  /// or the request was superseded.
  Future<bool> playUrl(String url);
  Future<void> stop();
  Stream<void> get onComplete;
  Future<void> dispose();
}

typedef PronounceHttpGet = Future<http.Response> Function(Uri url);

/// Timeout for pronounce fallback byte downloads.
const Duration kPronounceDownloadTimeout = Duration(seconds: 15);

const Set<String> _kAudioExtensions = {'.mp3', '.wav', '.m4a', '.ogg'};

final class MediaKitPronounceEngine implements PronounceAudioEngine {
  MediaKitPronounceEngine({
    RecordingPreviewTransport? player,
    this._ownsPlayer = true,
    AudioFocusCoordinator? audioFocus,
    PronounceHttpGet? httpGet,
    http.Client? httpClient,
    this._downloadTimeout = kPronounceDownloadTimeout,
  }) : _player =
           player ??
           RecordingPreviewPlayer(
             audioFocus: audioFocus,
             resolveAudioFocus: audioFocus == null
                 ? AudioFocusCoordinator.ensureProcessActive
                 : null,
           ),
       _customHttpGet = httpGet,
       _injectedClient = httpClient;

  static final _log = logNamed('Pronounce');

  final RecordingPreviewTransport _player;
  final bool _ownsPlayer;
  final PronounceHttpGet? _customHttpGet;
  final http.Client? _injectedClient;
  final Duration _downloadTimeout;
  http.Client? _ownedClient;
  final _complete = StreamController<void>.broadcast();
  StreamSubscription<void>? _sub;
  Directory? _tempDir;
  int _playGen = 0;
  bool _wired = false;
  bool _disposed = false;

  Future<http.Response> _get(Uri url) {
    final custom = _customHttpGet;
    if (custom != null) {
      return custom(url).timeout(_downloadTimeout);
    }
    final client = _injectedClient ?? (_ownedClient ??= http.Client());
    return client.get(url).timeout(_downloadTimeout);
  }

  void _ensureWired() {
    if (_wired) return;
    _wired = true;
    _sub = _player.completed.listen((_) {
      if (!_complete.isClosed) _complete.add(null);
    });
  }

  @override
  Stream<void> get onComplete => _complete.stream;

  @override
  Future<bool> playUrl(String url) async {
    if (_disposed) return false;
    final gen = ++_playGen;
    _ensureWired();
    await _player.stop();
    await _cleanupTempDir();
    if (_disposed || gen != _playGen) return false;
    try {
      return await _player.playUrl(url);
    } on Object catch (e, st) {
      if (_disposed || gen != _playGen) return false;
      _log.info('Direct URL playback failed; falling back to temp file', e, st);
    }
    return _playViaTempFile(url, gen);
  }

  Future<bool> _playViaTempFile(String url, int gen) async {
    final uri = Uri.parse(url);
    final response = await _get(uri);
    if (_disposed || gen != _playGen) return false;
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError(
        'Pronounce audio download failed: HTTP ${response.statusCode}',
      );
    }
    final bytes = response.bodyBytes;
    if (bytes.isEmpty) {
      throw StateError('Pronounce audio download returned empty body');
    }
    final ext = p.extension(uri.path).toLowerCase();
    final suffix = _kAudioExtensions.contains(ext) ? ext : '.mp3';
    final tempDir = await Directory.systemTemp.createTemp('enjoy_pronounce_');
    final tempFile = File(p.join(tempDir.path, 'audio$suffix'));
    try {
      await tempFile.writeAsBytes(bytes, flush: true);
      if (_disposed || gen != _playGen) {
        await _deleteDir(tempDir);
        return false;
      }
      _tempDir = tempDir;
      final started = await _player.playFile(tempFile.path);
      if (!started) {
        if (identical(_tempDir, tempDir)) {
          _tempDir = null;
        }
        await _deleteDir(tempDir);
      }
      return started;
    } on Object {
      if (identical(_tempDir, tempDir)) {
        _tempDir = null;
      }
      await _deleteDir(tempDir);
      rethrow;
    }
  }

  Future<void> _cleanupTempDir() async {
    final dir = _tempDir;
    _tempDir = null;
    if (dir != null) {
      await _deleteDir(dir);
    }
  }

  Future<void> _deleteDir(Directory dir) async {
    try {
      if (await dir.exists()) {
        await dir.delete(recursive: true);
      }
    } on Object catch (e, st) {
      _log.fine('pronounce temp dir cleanup failed', e, st);
    }
  }

  @override
  Future<void> stop() async {
    _playGen++;
    await _player.stop();
    await _cleanupTempDir();
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _playGen++;
    await _sub?.cancel();
    _sub = null;
    _ownedClient?.close();
    _ownedClient = null;
    try {
      if (_ownsPlayer) {
        await _player.dispose();
      }
    } finally {
      await _cleanupTempDir();
      if (!_complete.isClosed) {
        await _complete.close();
      }
    }
  }
}
