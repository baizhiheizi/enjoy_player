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
    final player = _player;
    if (_disposed || player == null || (!_playing && !player.state.playing)) {
      return;
    }
    await _pausePlayer(player, releaseFocus: false);
  }

  Future<void> _pausePlayer(
    mk.Player player, {
    required bool releaseFocus,
  }) async {
    final gen = ++_clipGeneration;
    final clipEnd = _activeClipEnd;
    final wasPaused = _paused;
    await _cancelClipWatcher();
    _paused = true;
    _playing = false;
    _cancelIdleTimer();
    try {
      await player.pause();
    } on Object {
      if (identical(_player, player) && !_disposed && _clipGeneration == gen) {
        _playing = player.state.playing;
        _paused = !_playing && wasPaused;
        if (_playing && clipEnd != null) _armClipEndWatcher(gen, clipEnd);
        if (!_playing && !_paused && !_opening) _armIdleTimer();
      }
      rethrow;
    }
    if (releaseFocus &&
        identical(_player, player) &&
        !_disposed &&
        _clipGeneration == gen) {
      _registeredFocus?.releasePreview(this);
    }
  }

  Future<void> _resumeForFocus() async {
    if (_disposed || _player == null || !_paused) return;
    await _resumeLoadedPlayer(_player!);
  }

  mk.Player _ensurePlayer() {
    final existing = _player;
    if (existing != null) return existing;
    _requireNotDisposed();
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
        if (!_playingController.isClosed) _playingController.add(isPlaying);
      }),
      player.stream.completed.where((ended) => ended).listen((_) {
        if (!identical(_player, player)) return;
        _resetMediaState(clearPath: false);
        _registeredFocus?.releasePreview(this);
        _armIdleTimer();
        if (!_completedController.isClosed) _completedController.add(null);
      }),
    ]);
  }

  void _resetMediaState({bool clearPath = true}) {
    if (clearPath) _loadedPath = null;
    _playing = false;
    _paused = false;
    _activeClipEnd = null;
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
    _resetMediaState();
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
  Future<void> play(String path) async => playFile(path);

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
      if (!await _verifyPlaybackFocus(player, gen)) return false;
      _loadedPath = loadedPath;
      await player.play();
      if (!await _verifyPlaybackFocus(player, gen, clearPath: true)) {
        return false;
      }
      _playing = true;
      if (clipEnd != null) _armClipEndWatcher(gen, clipEnd);
      return true;
    } catch (e, st) {
      _log.warning(failureMessage, e, st);
      _resetMediaState();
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
    final player = _player;
    if (player == null) {
      _clipGeneration++;
      await _cancelClipWatcher();
      return;
    }
    await _pausePlayer(player, releaseFocus: true);
  }

  /// Resumes a paused preview without reloading media.
  @override
  Future<bool> resume() async {
    _requireNotDisposed();
    final player = _player;
    if (player == null) return false;
    return _resumeLoadedPlayer(player);
  }

  Future<bool> _resumeLoadedPlayer(mk.Player player) async {
    final gen = _clipGeneration;
    _cancelIdleTimer();
    _ensureFocusRegistered();
    final focus = _registeredFocus;
    if (focus != null && !await focus.beginPreview(this)) return false;
    if (_disposed || gen != _clipGeneration || !identical(_player, player)) {
      return false;
    }
    if (focus != null && !focus.isPlaybackActive(this)) {
      focus.releasePreview(this);
      return false;
    }
    _paused = false;
    final clipEnd = _activeClipEnd;
    if (clipEnd != null) _armClipEndWatcher(gen, clipEnd);
    try {
      await player.play();
      if (!await _verifyPlaybackFocus(player, gen)) return false;
      _playing = true;
      return true;
    } on Object {
      _playing = false;
      focus?.releasePreview(this);
      _armIdleTimer();
      rethrow;
    }
  }

  Future<bool> _verifyPlaybackFocus(
    mk.Player player,
    int gen, {
    bool clearPath = false,
  }) async {
    if (_disposed || gen != _clipGeneration || !identical(_player, player)) {
      return false;
    }
    final focus = _registeredFocus;
    if (focus == null || focus.isPlaybackActive(this)) return true;
    await player.stop();
    if (clearPath) _loadedPath = null;
    focus.releasePreview(this);
    return false;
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
      await ((_playing || player.state.playing) ? pause() : resume());
      return;
    }
    await play(path);
  }

  @override
  Future<void> stop() async {
    if (_disposed) return;
    _clipGeneration++;
    await _cancelClipWatcher();
    _resetMediaState();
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
    _resetMediaState();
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
    if (_disposed) throw StateError('RecordingPreviewPlayer disposed');
  }

  Future<void> _cancelClipWatcher() async {
    await _clipEndSub?.cancel();
    _clipEndSub = null;
  }
}
