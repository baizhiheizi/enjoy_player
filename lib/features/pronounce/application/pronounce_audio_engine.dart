/// Thin playback engine for pronounce URLs (testable; not media_kit).
library;

import 'dart:async';
import 'dart:io' show Platform;

import 'package:audioplayers/audioplayers.dart';
import 'package:http/http.dart' as http;

import 'package:enjoy_player/core/logging/log.dart';

abstract interface class PronounceAudioEngine {
  Future<void> playUrl(String url);
  Future<void> stop();
  Stream<void> get onComplete;
  Future<void> dispose();
}

typedef PronounceHttpGet = Future<http.Response> Function(Uri url);

/// Timeout for pronounce fallback byte downloads.
const Duration kPronounceDownloadTimeout = Duration(seconds: 15);

final class AudioplayersPronounceEngine implements PronounceAudioEngine {
  AudioplayersPronounceEngine({
    AudioPlayer? player,
    PronounceHttpGet? httpGet,
    http.Client? httpClient,
    this._downloadTimeout = kPronounceDownloadTimeout,
  }) : _player = player ?? AudioPlayer(),
       _customHttpGet = httpGet,
       _injectedClient = httpClient;

  static final _log = logNamed('Pronounce');

  final AudioPlayer _player;
  final PronounceHttpGet? _customHttpGet;
  final http.Client? _injectedClient;
  final Duration _downloadTimeout;
  http.Client? _ownedClient;
  final _complete = StreamController<void>.broadcast();
  StreamSubscription<void>? _sub;
  bool _wired = false;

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
    _sub = _player.onPlayerComplete.listen((_) {
      if (!_complete.isClosed) _complete.add(null);
    });
  }

  @override
  Stream<void> get onComplete => _complete.stream;

  @override
  Future<void> playUrl(String url) async {
    _ensureWired();
    await _player.stop();
    if (Platform.isWindows) {
      await _playFromBytes(url);
      return;
    }
    try {
      await _player.play(UrlSource(url));
    } on Object catch (e, st) {
      _log.info('UrlSource failed; falling back to BytesSource', e, st);
      await _playFromBytes(url);
    }
  }

  Future<void> _playFromBytes(String url) async {
    final response = await _get(Uri.parse(url));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError(
        'Pronounce audio download failed: HTTP ${response.statusCode}',
      );
    }
    final bytes = response.bodyBytes;
    if (bytes.isEmpty) {
      throw StateError('Pronounce audio download returned empty body');
    }
    await _player.play(BytesSource(bytes));
  }

  @override
  Future<void> stop() => _player.stop();

  @override
  Future<void> dispose() async {
    await _sub?.cancel();
    _sub = null;
    _ownedClient?.close();
    _ownedClient = null;
    await _player.dispose();
    await _complete.close();
  }
}
