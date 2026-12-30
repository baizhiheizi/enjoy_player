/// Dedicated lazy [media_kit.Player] for short previews and shadow-reading
/// takes (ADR-0003 scope).
///
/// Separate from [PlayerController]'s engine so lesson playback is not replaced.
/// Native allocation is deferred until first playback and released after
/// [kRecordingPreviewIdleTimeout] while stopped or completed.
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:media_kit/media_kit.dart' as mk;

import 'package:enjoy_player/core/audio/audio_focus_coordinator.dart';
import 'package:enjoy_player/core/audio/media_kit_init.dart';
import 'package:enjoy_player/core/audio/recording_preview_playback.dart';
import 'package:enjoy_player/core/logging/log.dart';

export 'package:enjoy_player/core/audio/recording_preview_playback.dart';

final _log = logNamed('recordingPreview');

const Duration kRecordingPreviewIdleTimeout = Duration(seconds: 60);

void _noop() {}

/// Wraps a lazily allocated, idle-disposable `media_kit` player for local
/// previews and short remote audio clips.
class RecordingPreviewPlayer implements RecordingPreviewTransport {
  RecordingPreviewPlayer({
    this._idleTimeout = kRecordingPreviewIdleTimeout,
    this._audioFocus,
    this._resolveAudioFocus,
    mk.Player Function()? playerFactory,
    void Function()? ensureInitialized,
  }) : _playerFactory = playerFactory ?? mk.Player.new,
       _ensureInitialized =
           ensureInitialized ??
           (playerFactory == null ? ensureMediaKitInitialized : _noop);

  final Duration _idleTimeout;
  final AudioFocusCoordinator? _audioFocus;
  final AudioFocusCoordinator? Function()? _resolveAudioFocus;
  final mk.Player Function() _playerFactory;
  final void Function() _ensureInitialized;

  final StreamController<Duration> _positionController =
      StreamController<Duration>.broadcast();
  final StreamController<Duration> _durationController =
      StreamController<Duration>.broadcast();
  final StreamController<bool> _playingController =
      StreamController<bool>.broadcast();
  final StreamController<void> _completedController =
      StreamController<void>.broadcast();
  final List<StreamSubscription<Object?>> _playerSubs =
      <StreamSubscription<Object?>>[];

  mk.Player? _player;
  Timer? _idleTimer;
  StreamSubscription<Duration>? _clipEndSub;
  Duration? _activeClipEnd;
  AudioFocusCoordinator? _registeredFocus;
  void Function()? _unregisterFocus;
  String? _loadedPath;
  int _clipGeneration = 0;
  bool _disposed = false;
  bool _opening = false;
  bool _playing = false;
  bool _paused = false;

  @visibleForTesting
  bool get hasNativePlayer => _player != null;

  @override
  String? get loadedPath => _loadedPath;

  @override
  Stream<Duration> get position => _positionController.stream;

  @override
  Stream<Duration> get duration => _durationController.stream;

  @override
  Stream<bool> get playing => _playingController.stream;

  @override
  Stream<void> get completed => _completedController.stream;

  AudioFocusCoordinator? get _effectiveFocus =>
      _audioFocus ?? _resolveAudioFocus?.call();

  void _ensureFocusRegistered() {
    final focus = _effectiveFocus;
    if (identical(focus, _registeredFocus)) return;
    _unregisterFocus?.call();
    _unregisterFocus = null;
    _registeredFocus = focus;
    if (focus == null) return;
    _unregisterFocus = focus.registerPreview(
      this,
      AudioFocusClientCallbacks(
        pause: _pauseForFocus,
        resume: _resumeForFocus,
        isPlaying: () => _playing,
      ),
    );
  }

  Future<void> _pauseForFocus() async {
    if (_disposed || _player == null || !_playing) return;
    _clipGeneration++;
    await _cancelClipWatcher();
    _paused = true;
    _playing = false;
    _cancelIdleTimer();
    await _player?.pause();
  }

  Future<void> _resumeForFocus() async {
    if (_disposed || _player == null || !_paused) return;
    final gen = _clipGeneration;
    _cancelIdleTimer();
    _ensureFocusRegistered();
    final focus = _registeredFocus;
    if (focus != null && !await focus.beginPreview(this)) return;
    if (_disposed ||
        gen != _clipGeneration ||
        (focus != null && !focus.isPlaybackActive(this))) {
      focus?.releasePreview(this);
      return;
    }
    _paused = false;
    final clipEnd = _activeClipEnd;
    if (clipEnd != null) _armClipEndWatcher(gen, clipEnd);
    await _player?.play();
  }

  mk.Player _ensurePlayer() {
    final existing = _player;
    if (existing != null) return existing;
    if (_disposed) {
      throw StateError('RecordingPreviewPlayer disposed');
    }
    _ensureInitialized();
    final created = _playerFactory();
    _player = created;
    _attachPlayerStreams(created);
    return created;
  }

  void _attachPlayerStreams(mk.Player player) {
    unawaited(_cancelPlayerSubs());
    _playerSubs.addAll([
      player.stream.position.listen((event) {
        if (identical(_player, player) && !_positionController.isClosed) {
          _positionController.add(event);
        }
      }),
      player.stream.duration.listen((event) {
        if (identical(_player, player) && !_durationController.isClosed) {
          _durationController.add(event);
        }
      }),
      player.stream.playing.listen((isPlaying) {
        if (!identical(_player, player)) return;
        _playing = isPlaying;
        if (isPlaying) {
          _paused = false;
          _cancelIdleTimer();
        } else if (!_paused && !_opening) {
          _armIdleTimer();
          _registeredFocus?.releasePreview(this);
        }
        if (!_playingController.isClosed) {
          _playingController.add(isPlaying);
        }
      }),
      player.stream.completed.where((ended) => ended).listen((_) {
        if (!identical(_player, player)) return;
        _playing = false;
        _paused = false;
        _activeClipEnd = null;
        _registeredFocus?.releasePreview(this);
        _armIdleTimer();
        if (!_completedController.isClosed) {
          _completedController.add(null);
        }
      }),
    ]);
  }

  Future<void> _cancelPlayerSubs() async {
    if (_playerSubs.isEmpty) return;
    final subs = List<StreamSubscription<Object?>>.of(_playerSubs);
    _playerSubs.clear();
    await Future.wait(subs.map((sub) => sub.cancel()));
  }

  void _cancelIdleTimer() {
    _idleTimer?.cancel();
    _idleTimer = null;
  }

  void _armIdleTimer() {
    _cancelIdleTimer();
    if (_disposed || _player == null || _playing || _paused || _opening) return;
    _idleTimer = Timer(_idleTimeout, () {
      _idleTimer = null;
      unawaited(_releaseNativePlayerForIdle());
    });
  }

  Future<void> _releaseNativePlayerForIdle() async {
    if (_disposed || _playing || _paused || _opening) return;
    final player = _player;
    if (player == null) return;
    _player = null;
    _loadedPath = null;
    _playing = false;
    _paused = false;
    _activeClipEnd = null;
    _clipGeneration++;
    await _cancelClipWatcher();
    await _cancelPlayerSubs();
    _registeredFocus?.releasePreview(this);
    try {
      await player.dispose();
    } on Object catch (e, st) {
      _log.warning('idle preview player dispose failed', e, st);
    }
  }

  /// Plays [path] from disk from the start; stops any current preview first.
  @override
  Future<void> play(String path) async {
    await playFile(path);
  }

  /// Plays [path] from disk, returning `false` if audio focus was denied.
  @override
  Future<bool> playFile(String path) async {
    _requireNotDisposed();
    final file = File(path);
    if (!await file.exists()) {
      throw StateError('Recording file missing: $path');
    }
    _requireNotDisposed();
    final abs = file.absolute.path;
    final uri = Uri.file(abs).toString();
    return _openAndPlay(
      media: mk.Media(uri),
      loadedPath: abs,
      failureMessage: 'preview playback failed',
    );
  }

  /// Streams [url] directly through `media_kit`, returning `false` if audio
  /// focus was denied.
  @override
  Future<bool> playUrl(String url) {
    _requireNotDisposed();
    return _openAndPlay(
      media: mk.Media(url),
      loadedPath: null,
      failureMessage: 'preview url playback failed',
    );
  }

  void _armClipEndWatcher(int gen, Duration end) {
    _clipEndSub = armClipEndWatcher(
      position: _positionController.stream,
      end: end,
      onEnd: () {
        if (gen != _clipGeneration || _disposed) return;
        unawaited(stop());
      },
    );
  }

  Future<bool> _openAndPlay({
    required mk.Media media,
    required String? loadedPath,
    required String failureMessage,
    Duration? clipEnd,
  }) async {
    final gen = ++_clipGeneration;
    _cancelIdleTimer();
    _opening = true;
    _paused = false;
    _activeClipEnd = clipEnd;
    try {
      await _cancelClipWatcher();
      final current = _player;
      if (current != null) {
        await current.stop();
        _playing = false;
      }
      _loadedPath = null;
      if (_disposed || gen != _clipGeneration) return false;
      _ensureFocusRegistered();
      final focus = _registeredFocus;
      if (focus != null && !await focus.beginPreview(this)) return false;
      if (_disposed || gen != _clipGeneration) return false;
      final player = _ensurePlayer();
      await player.open(media, play: false);
      if (_disposed ||
          gen != _clipGeneration ||
          (focus != null && !focus.isPlaybackActive(this))) {
        await player.stop();
        focus?.releasePreview(this);
        return false;
      }
      _loadedPath = loadedPath;
      await player.play();
      if (_disposed ||
          gen != _clipGeneration ||
          (focus != null && !focus.isPlaybackActive(this))) {
        await player.stop();
        _loadedPath = null;
        focus?.releasePreview(this);
        return false;
      }
      _playing = true;
      if (clipEnd != null) _armClipEndWatcher(gen, clipEnd);
      return true;
    } catch (e, st) {
      _log.warning(failureMessage, e, st);
      _playing = false;
      _loadedPath = null;
      _activeClipEnd = null;
      rethrow;
    } finally {
      _opening = false;
      if (!_playing && !_paused && !_disposed && _player != null) {
        _armIdleTimer();
      }
    }
  }

  /// Seeks within the currently loaded media; no-op if nothing is allocated.
  @override
  Future<void> seek(Duration position) async {
    _requireNotDisposed();
    final player = _player;
    if (player == null) return;
    await player.seek(position);
  }

  /// Pauses playback while retaining the native player for [resume].
  @override
  Future<void> pause() async {
    if (_disposed) return;
    _clipGeneration++;
    await _cancelClipWatcher();
    final player = _player;
    if (player == null) return;
    _paused = true;
    _playing = false;
    _cancelIdleTimer();
    _registeredFocus?.releasePreview(this);
    await player.pause();
  }

  /// Resumes a paused preview without reloading media.
  @override
  Future<void> resume() async {
    _requireNotDisposed();
    final player = _player;
    if (player == null) return;
    final gen = _clipGeneration;
    _cancelIdleTimer();
    _ensureFocusRegistered();
    final focus = _registeredFocus;
    if (focus != null && !await focus.beginPreview(this)) return;
    if (_disposed ||
        gen != _clipGeneration ||
        !identical(_player, player) ||
        (focus != null && !focus.isPlaybackActive(this))) {
      focus?.releasePreview(this);
      return;
    }
    _paused = false;
    final clipEnd = _activeClipEnd;
    if (clipEnd != null) _armClipEndWatcher(gen, clipEnd);
    try {
      await player.play();
      _playing = true;
    } on Object {
      _playing = false;
      focus?.releasePreview(this);
      _armIdleTimer();
      rethrow;
    }
  }

  /// Plays [path] from [start] until [end], then [stop]s.
  @override
  Future<void> playClip(String path, Duration start, Duration end) async {
    _requireNotDisposed();
    if (end <= start) {
      throw ArgumentError.value(end, 'end', 'must be greater than start');
    }
    final file = File(path);
    if (!await file.exists()) {
      throw StateError('Recording file missing: $path');
    }
    _requireNotDisposed();
    final abs = file.absolute.path;
    final uri = Uri.file(abs).toString();
    await _openAndPlay(
      media: mk.Media(uri, start: start, end: end),
      loadedPath: abs,
      clipEnd: end,
      failureMessage: 'preview clip playback failed',
    );
  }

  /// If [path] is already loaded, toggles play/pause; otherwise opens and plays it.
  @override
  Future<void> playOrPauseTake(String path) async {
    _requireNotDisposed();
    final abs = File(path).absolute.path;
    final player = _player;
    if (_loadedPath != null && _loadedPath == abs && player != null) {
      await _cancelClipWatcher();
      _activeClipEnd = null;
      final currentlyPlaying = _playing || player.state.playing;
      if (currentlyPlaying) {
        await pause();
      } else {
        await resume();
      }
      return;
    }
    await play(path);
  }

  @override
  Future<void> stop() async {
    if (_disposed) return;
    _clipGeneration++;
    await _cancelClipWatcher();
    _loadedPath = null;
    _paused = false;
    _playing = false;
    _activeClipEnd = null;
    _registeredFocus?.releasePreview(this);
    final player = _player;
    if (player != null) {
      await player.stop();
      _armIdleTimer();
    }
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _clipGeneration++;
    _cancelIdleTimer();
    _unregisterFocus?.call();
    _unregisterFocus = null;
    _registeredFocus = null;
    _loadedPath = null;
    _playing = false;
    _paused = false;
    _activeClipEnd = null;
    await _cancelClipWatcher();
    await _cancelPlayerSubs();
    final player = _player;
    _player = null;
    try {
      await player?.dispose();
    } finally {
      await Future.wait([
        if (!_positionController.isClosed) _positionController.close(),
        if (!_durationController.isClosed) _durationController.close(),
        if (!_playingController.isClosed) _playingController.close(),
        if (!_completedController.isClosed) _completedController.close(),
      ]);
    }
  }

  void _requireNotDisposed() {
    if (_disposed) {
      throw StateError('RecordingPreviewPlayer disposed');
    }
  }

  Future<void> _cancelClipWatcher() async {
    await _clipEndSub?.cancel();
    _clipEndSub = null;
  }
}
