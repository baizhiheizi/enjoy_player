/// Cross-engine audio focus, interruption, and capture-session coordinator.
library;

import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:enjoy_player/core/audio/audio_session_adapter.dart';
import 'package:enjoy_player/core/logging/log.dart';

export 'package:enjoy_player/core/audio/audio_session_adapter.dart';

final _log = logNamed('audioFocus');

/// Registered pause/resume callbacks for a lesson or preview audio client.
final class AudioFocusClientCallbacks {
  const AudioFocusClientCallbacks({
    required this.pause,
    this.resume,
    this.isPlaying,
  });

  final FutureOr<void> Function() pause;
  final FutureOr<void> Function()? resume;
  final bool Function()? isPlaying;
}

/// Coordinates exclusive audio focus across lesson playback, preview players,
/// and microphone capture, plus OS interruptions and noisy-route events.
final class AudioFocusCoordinator {
  AudioFocusCoordinator({AudioSessionAdapter? sessionAdapter})
    : _session = sessionAdapter ?? _createDefaultAdapter();

  static AudioSessionAdapter Function()? _defaultAdapterFactory;
  static AudioFocusCoordinator? _processActive;
  static bool _bootstrapped = false;
  static final Map<Object, AudioFocusClientCallbacks> _processLessons =
      <Object, AudioFocusClientCallbacks>{};

  static AudioSessionAdapter _createDefaultAdapter() =>
      _defaultAdapterFactory?.call() ?? PlatformAudioSessionAdapter();

  /// Active process coordinator bound by [audioFocusCoordinatorProvider] or
  /// lazily created on cold-start lesson playback.
  static AudioFocusCoordinator? get processActive => _processActive;

  /// Returns the active process coordinator, lazily creating and attaching a
  /// bootstrap instance on cold start so lesson-only playback receives OS
  /// interruptions and noisy-route events before any preview is constructed.
  static AudioFocusCoordinator ensureProcessActive() {
    final existing = _processActive;
    if (existing != null) return existing;
    final created = AudioFocusCoordinator().._attachAsProcessActive();
    _bootstrapped = true;
    return created;
  }

  static AudioFocusCoordinator? _claimBootstrapProcessActive() {
    if (!_bootstrapped) return null;
    _bootstrapped = false;
    return _processActive;
  }

  /// Registers a lesson playback client when no explicit coordinator was
  /// injected (e.g. lazily constructed `MediaKitPlayerEngine` instances).
  static void Function() registerProcessLesson(
    Object token,
    AudioFocusClientCallbacks callbacks,
  ) {
    _processLessons[token] = callbacks;
    return () {
      _processLessons.remove(token);
      _processActive?._clearTokenState(token);
    };
  }

  @visibleForTesting
  static void setDefaultSessionAdapterFactoryForTesting(
    AudioSessionAdapter Function()? factory,
  ) {
    _defaultAdapterFactory = factory;
  }

  @visibleForTesting
  static Future<void> resetProcessActiveForTesting() async {
    _bootstrapped = false;
    _processLessons.clear();
    final active = _processActive;
    _processActive = null;
    await active?.dispose();
  }

  final AudioSessionAdapter _session;
  final Map<Object, AudioFocusClientCallbacks> _lessons =
      <Object, AudioFocusClientCallbacks>{};
  final Map<Object, AudioFocusClientCallbacks> _previews =
      <Object, AudioFocusClientCallbacks>{};
  final Set<Object> _captureTokens = <Object>{};
  final Set<Object> _interruptedLessons = <Object>{};
  final Set<Object> _interruptedPreviews = <Object>{};

  Object? _activeLesson;
  Object? _activePreview;
  StreamSubscription<AudioInterruptionEvent>? _interruptionSub;
  StreamSubscription<void>? _noisySub;
  bool _listening = false;
  bool _disposed = false;
  bool _useProcessLessons = false;
  bool _playbackConfigured = false;
  bool _sessionActive = false;
  int _focusGen = 0;
  Future<void> _sessionTail = Future<void>.value();

  /// Whether a microphone capture currently owns exclusive focus.
  bool get isCapturing => _captureTokens.isNotEmpty;

  bool get _hasAnyOwner =>
      _activeLesson != null ||
      _activePreview != null ||
      _captureTokens.isNotEmpty;

  /// Whether [token] still holds a valid playback grant outside capture.
  bool isPlaybackActive(Object token) =>
      !_disposed &&
      !isCapturing &&
      (identical(_activeLesson, token) || identical(_activePreview, token));

  Map<Object, AudioFocusClientCallbacks> get _effectiveLessons =>
      _useProcessLessons ? {..._processLessons, ..._lessons} : _lessons;

  bool _isGrantStillValid(int gen) =>
      !_disposed && !isCapturing && gen == _focusGen;

  /// Registers a lesson player with this coordinator; returns an unregister fn.
  void Function() registerLesson(
    Object token,
    AudioFocusClientCallbacks callbacks,
  ) {
    _lessons[token] = callbacks;
    return () {
      _lessons.remove(token);
      _clearTokenState(token);
    };
  }

  /// Registers a preview player with this coordinator; returns an unregister fn.
  void Function() registerPreview(
    Object token,
    AudioFocusClientCallbacks callbacks,
  ) {
    _previews[token] = callbacks;
    return () {
      _previews.remove(token);
      _clearTokenState(token);
    };
  }

  /// Requests focus for lesson playback, returning `false` if capture is active
  /// or OS focus activation is denied/superseded.
  Future<bool> beginLesson(Object token) =>
      _beginPlayback(token: token, isLesson: true);

  /// Releases focus held by lesson [token] and deactivates the session when no
  /// other owner holds focus.
  void releaseLesson(Object token) {
    if (identical(_activeLesson, token)) _activeLesson = null;
    _interruptedLessons.remove(token);
    _scheduleDeactivateIfIdle();
  }

  /// Requests focus for preview playback, returning `false` if capture is
  /// active or OS focus activation is denied/superseded.
  Future<bool> beginPreview(Object token) =>
      _beginPlayback(token: token, isLesson: false);

  /// Releases focus held by preview [token] and deactivates the session when no
  /// other owner holds focus.
  void releasePreview(Object token) {
    if (identical(_activePreview, token)) _activePreview = null;
    _interruptedPreviews.remove(token);
    _scheduleDeactivateIfIdle();
  }

  Future<bool> _beginPlayback({
    required Object token,
    required bool isLesson,
  }) async {
    if (_disposed || isCapturing) return false;
    _ensureListening();
    final gen = ++_focusGen;
    if (isLesson) {
      _interruptedLessons.remove(token);
      _interruptedPreviews.clear();
      _activeLesson = token;
      _activePreview = null;
      await Future.wait([
        _pauseAllPreviews(),
        _pauseOtherLessons(except: token),
      ]);
    } else {
      _interruptedPreviews.remove(token);
      _interruptedLessons.clear();
      _activePreview = token;
      _activeLesson = null;
      await Future.wait([
        _pauseAllLessons(),
        _pauseOtherPreviews(except: token),
      ]);
    }
    if (!_isGrantStillValid(gen)) {
      _releaseOwnerIfMatch(token, isLesson: isLesson);
      return false;
    }
    final granted = await _enqueueSession<bool>(() async {
      if (!_isGrantStillValid(gen)) return false;
      if (!_playbackConfigured) {
        await _session.configurePlayback();
        _playbackConfigured = true;
      }
      if (!_isGrantStillValid(gen)) return false;
      final ok = await _session.setActive(true);
      if (!ok || !_isGrantStillValid(gen)) {
        if (ok && !_hasAnyOwner && !_disposed) {
          await _session.setActive(false);
          _sessionActive = false;
        }
        return false;
      }
      _sessionActive = true;
      return true;
    }, onError: false);
    if (!granted) {
      _releaseOwnerIfMatch(token, isLesson: isLesson);
      return false;
    }
    return true;
  }

  void _releaseOwnerIfMatch(Object token, {required bool isLesson}) {
    if (isLesson && identical(_activeLesson, token)) {
      _activeLesson = null;
    } else if (!isLesson && identical(_activePreview, token)) {
      _activePreview = null;
    }
  }

  /// Acquires exclusive recording focus, invalidating pending playback grants
  /// and returning `false` if OS activation is denied.
  Future<bool> beginCapture(Object token) async {
    if (_disposed) return false;
    _ensureListening();
    _focusGen++;
    _captureTokens.add(token);
    _interruptedLessons.clear();
    _interruptedPreviews.clear();
    _activeLesson = null;
    _activePreview = null;
    await Future.wait([_pauseAllLessons(), _pauseAllPreviews()]);
    if (_disposed || !_captureTokens.contains(token)) return false;
    final granted = await _enqueueSession<bool>(() async {
      if (_disposed || !_captureTokens.contains(token)) return false;
      if (_sessionActive && !_playbackConfigured) return true;
      _playbackConfigured = false;
      await _session.configureRecording();
      if (_disposed || !_captureTokens.contains(token)) return false;
      final ok = await _session.setActive(true);
      if (!ok) {
        _sessionActive = false;
        _captureTokens.remove(token);
        if (!_disposed && _captureTokens.isEmpty) {
          await _session.configurePlayback();
          _playbackConfigured = true;
        }
        return false;
      }
      _sessionActive = true;
      return true;
    }, onError: false);
    if (!granted) {
      _captureTokens.remove(token);
      return false;
    }
    return true;
  }

  /// Releases recording focus for [token] and restores playback configuration
  /// once no captures remain active.
  Future<void> endCapture(Object token) async {
    if (!_captureTokens.remove(token)) return;
    if (_captureTokens.isNotEmpty) return;
    await _enqueueSession<void>(() async {
      if (_disposed || _captureTokens.isNotEmpty) return;
      if (_sessionActive) {
        await _session.setActive(false);
        _sessionActive = false;
      }
      await _session.configurePlayback();
      _playbackConfigured = true;
    }, onError: null);
  }

  void _scheduleDeactivateIfIdle() {
    if (_disposed || _hasAnyOwner || !_sessionActive) return;
    unawaited(
      _enqueueSession<void>(() async {
        if (_disposed || _hasAnyOwner || !_sessionActive) return;
        await _session.setActive(false);
        _sessionActive = false;
      }, onError: null),
    );
  }

  void _clearTokenState(Object token) {
    if (identical(_activeLesson, token)) _activeLesson = null;
    if (identical(_activePreview, token)) _activePreview = null;
    _interruptedLessons.remove(token);
    _interruptedPreviews.remove(token);
    _scheduleDeactivateIfIdle();
  }

  void _ensureListening() {
    if (_listening || _disposed) return;
    _listening = true;
    _interruptionSub = _session.interruptions.listen(
      (event) => unawaited(_handleInterruption(event)),
      onError: (Object e, StackTrace st) {
        _log.fine('interruption subscription error', e, st);
      },
    );
    _noisySub = _session.becomingNoisy.listen(
      (_) => unawaited(_handleBecomingNoisy()),
      onError: (Object e, StackTrace st) {
        _log.fine('becoming-noisy subscription error', e, st);
      },
    );
  }

  Future<void> _handleInterruption(AudioInterruptionEvent event) async {
    if (_disposed) return;
    if (event.begin) {
      if (event.type == AudioInterruptionType.duck) return;
      _recordInterruptedClients();
      await Future.wait([_pauseAllLessons(), _pauseAllPreviews()]);
      return;
    }
    final lessonsToResume = List<Object>.of(_interruptedLessons);
    final previewsToResume = List<Object>.of(_interruptedPreviews);
    _interruptedLessons.clear();
    _interruptedPreviews.clear();
    if (event.type != AudioInterruptionType.pause || isCapturing) return;
    final lessons = _effectiveLessons;
    for (final token in lessonsToResume) {
      await _invokeSafe(lessons[token]?.resume, 'resume lesson');
    }
    for (final token in previewsToResume) {
      await _invokeSafe(_previews[token]?.resume, 'resume preview');
    }
  }

  Future<void> _handleBecomingNoisy() async {
    if (_disposed) return;
    _interruptedLessons.clear();
    _interruptedPreviews.clear();
    _activeLesson = null;
    _activePreview = null;
    await Future.wait([_pauseAllLessons(), _pauseAllPreviews()]);
    _scheduleDeactivateIfIdle();
  }

  void _recordInterruptedClients() {
    _interruptedLessons.clear();
    _interruptedPreviews.clear();
    final lessons = _effectiveLessons;
    for (final entry in lessons.entries) {
      final playing = entry.value.isPlaying?.call() ?? false;
      if (playing || identical(_activeLesson, entry.key)) {
        _interruptedLessons.add(entry.key);
      }
    }
    for (final entry in _previews.entries) {
      final playing = entry.value.isPlaying?.call() ?? false;
      if (playing || identical(_activePreview, entry.key)) {
        _interruptedPreviews.add(entry.key);
      }
    }
  }

  Future<void> _pauseAllLessons() => _pauseOtherLessons(except: null);

  Future<void> _pauseOtherLessons({required Object? except}) async {
    final entries = List<MapEntry<Object, AudioFocusClientCallbacks>>.of(
      _effectiveLessons.entries,
    );
    await Future.wait([
      for (final entry in entries)
        if (!identical(entry.key, except))
          _invokeSafe(entry.value.pause, 'pause lesson'),
    ]);
  }

  Future<void> _pauseAllPreviews() => _pauseOtherPreviews(except: null);

  Future<void> _pauseOtherPreviews({required Object? except}) async {
    final entries = List<MapEntry<Object, AudioFocusClientCallbacks>>.of(
      _previews.entries,
    );
    await Future.wait([
      for (final entry in entries)
        if (!identical(entry.key, except))
          _invokeSafe(entry.value.pause, 'pause preview'),
    ]);
  }

  Future<void> _invokeSafe(
    FutureOr<void> Function()? action,
    String label,
  ) async {
    if (action == null) return;
    try {
      await action();
    } on Object catch (e, st) {
      _log.warning('audio focus $label failed', e, st);
    }
  }

  Future<T> _enqueueSession<T>(
    Future<T> Function() task, {
    required T onError,
  }) {
    final completer = Completer<T>();
    final next = _sessionTail.then((_) async {
      try {
        completer.complete(await task());
      } on Object catch (e, st) {
        _log.warning('audio session transition failed', e, st);
        completer.complete(onError);
      }
    });
    _sessionTail = next;
    return completer.future;
  }

  void _attachAsProcessActive() {
    _useProcessLessons = true;
    _processActive = this;
  }

  void _detachAsProcessActive() {
    _useProcessLessons = false;
    if (identical(_processActive, this)) {
      _processActive = null;
      _bootstrapped = false;
    }
  }

  /// Cancels audio-session listeners and clears registered callbacks.
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _focusGen++;
    _detachAsProcessActive();
    _lessons.clear();
    _previews.clear();
    _captureTokens.clear();
    _interruptedLessons.clear();
    _interruptedPreviews.clear();
    _sessionActive = false;
    await _interruptionSub?.cancel();
    _interruptionSub = null;
    await _noisySub?.cancel();
    _noisySub = null;
    await _session.dispose();
  }
}

final audioFocusCoordinatorProvider = Provider<AudioFocusCoordinator>((ref) {
  final coordinator =
      AudioFocusCoordinator._claimBootstrapProcessActive() ??
      (AudioFocusCoordinator().._attachAsProcessActive());
  ref.onDispose(() {
    unawaited(coordinator.dispose());
  });
  return coordinator;
});
