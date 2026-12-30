/// Cross-engine audio focus, interruption, and capture-session coordinator.
library;

import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:enjoy_player/core/audio/audio_focus_clients.dart';
import 'package:enjoy_player/core/audio/audio_session_adapter.dart';
import 'package:enjoy_player/core/logging/log.dart';

export 'package:enjoy_player/core/audio/audio_focus_clients.dart'
    show AudioFocusClientCallbacks;
export 'package:enjoy_player/core/audio/audio_session_adapter.dart';

final _log = logNamed('audioFocus');

/// Coordinates exclusive audio focus across lesson playback, preview players,
/// and microphone capture, plus OS interruptions and noisy-route events.
final class AudioFocusCoordinator {
  AudioFocusCoordinator({AudioSessionAdapter? sessionAdapter})
    : _session = sessionAdapter ?? _createDefaultAdapter();

  static AudioSessionAdapter Function()? _defaultAdapterFactory;
  static AudioFocusCoordinator? _processActive;
  static bool _bootstrapped = false;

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
    AudioFocusClientRegistry.processLessons[token] = callbacks;
    return () {
      AudioFocusClientRegistry.processLessons.remove(token);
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
    AudioFocusClientRegistry.processLessons.clear();
    final active = _processActive;
    _processActive = null;
    await active?.dispose();
  }

  final AudioSessionAdapter _session;
  final AudioFocusClientRegistry _clients = AudioFocusClientRegistry();
  final Set<Object> _captureTokens = <Object>{};

  Object? _activeLesson;
  Object? _activePreview;
  int _activeLessonGen = 0;
  int _activePreviewGen = 0;
  final Map<Object, int> _captureTokenGens = <Object, int>{};
  StreamSubscription<AudioInterruptionEvent>? _interruptionSub;
  StreamSubscription<void>? _noisySub;
  bool _listening = false;
  bool _disposed = false;
  bool _useProcessLessons = false;
  bool _playbackConfigured = false;
  bool _sessionActive = false;
  bool _interrupted = false;
  int _focusGen = 0;
  int _interruptionGen = 0;
  Future<void> _sessionTail = Future<void>.value();

  /// Whether a microphone capture currently owns exclusive focus.
  bool get isCapturing => _captureTokens.isNotEmpty;

  bool get _hasAnyOwner =>
      _activeLesson != null ||
      _activePreview != null ||
      _captureTokens.isNotEmpty;

  /// Whether [token] still holds a valid playback grant outside capture and
  /// active OS interruptions.
  bool isPlaybackActive(Object token) =>
      !_disposed &&
      !isCapturing &&
      !_interrupted &&
      (identical(_activeLesson, token) || identical(_activePreview, token));

  bool _isGrantStillValid(int gen) =>
      !_disposed && !isCapturing && !_interrupted && gen == _focusGen;

  /// Registers a lesson player with this coordinator; returns an unregister fn.
  void Function() registerLesson(
    Object token,
    AudioFocusClientCallbacks callbacks,
  ) {
    _clients.lessons[token] = callbacks;
    return () {
      _clients.lessons.remove(token);
      _clearTokenState(token);
    };
  }

  /// Registers a preview player with this coordinator; returns an unregister fn.
  void Function() registerPreview(
    Object token,
    AudioFocusClientCallbacks callbacks,
  ) {
    _clients.previews[token] = callbacks;
    return () {
      _clients.previews.remove(token);
      _clearTokenState(token);
    };
  }

  /// Requests focus for lesson playback, returning `false` if capture is active
  /// or OS focus activation is denied/superseded.
  Future<bool> beginLesson(Object token) =>
      _beginPlayback(token: token, isLesson: true);

  bool _ownsPlaybackGrant(
    Object token, {
    required bool isLesson,
    required int gen,
  }) =>
      _isGrantStillValid(gen) &&
      (isLesson
          ? identical(_activeLesson, token) && _activeLessonGen == gen
          : identical(_activePreview, token) && _activePreviewGen == gen);

  /// Releases focus held by lesson [token] and deactivates the session when no
  /// other owner holds focus.
  void releaseLesson(Object token) => _releasePlayback(token, isLesson: true);

  /// Requests focus for preview playback, returning `false` if capture is
  /// active or OS focus activation is denied/superseded.
  Future<bool> beginPreview(Object token) =>
      _beginPlayback(token: token, isLesson: false);

  /// Releases focus held by preview [token] and deactivates the session when no
  /// other owner holds focus.
  void releasePreview(Object token) => _releasePlayback(token, isLesson: false);

  Future<bool> _beginPlayback({
    required Object token,
    required bool isLesson,
  }) async {
    if (_disposed || isCapturing || _interrupted) return false;
    _ensureListening();
    final gen = ++_focusGen;
    _clients.clearInterrupted();
    _activeLesson = isLesson ? token : null;
    _activeLessonGen = isLesson ? gen : 0;
    _activePreview = isLesson ? null : token;
    _activePreviewGen = isLesson ? 0 : gen;
    await Future.wait([
      _clients.pauseLessons(
        useProcessLessons: _useProcessLessons,
        except: isLesson ? token : null,
      ),
      _clients.pausePreviews(except: isLesson ? null : token),
    ]);
    if (!_ownsPlaybackGrant(token, isLesson: isLesson, gen: gen)) {
      _releaseOwnerIfMatch(token, isLesson: isLesson, gen: gen);
      return false;
    }
    final granted = await _enqueueSession<bool>(() async {
      if (!_ownsPlaybackGrant(token, isLesson: isLesson, gen: gen)) {
        return false;
      }
      if (!_playbackConfigured) {
        await _session.configurePlayback();
        _playbackConfigured = true;
      }
      if (!_ownsPlaybackGrant(token, isLesson: isLesson, gen: gen)) {
        return false;
      }
      final ok = await _session.setActive(true);
      if (!ok || !_ownsPlaybackGrant(token, isLesson: isLesson, gen: gen)) {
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
      _releaseOwnerIfMatch(token, isLesson: isLesson, gen: gen);
      return false;
    }
    return true;
  }

  void _releaseOwnerIfMatch(
    Object token, {
    required bool isLesson,
    required int gen,
  }) {
    if (isLesson &&
        identical(_activeLesson, token) &&
        _activeLessonGen == gen) {
      _activeLesson = null;
      _activeLessonGen = 0;
    } else if (!isLesson &&
        identical(_activePreview, token) &&
        _activePreviewGen == gen) {
      _activePreview = null;
      _activePreviewGen = 0;
    }
  }

  void _clearPlaybackOwners() {
    _activeLesson = null;
    _activeLessonGen = 0;
    _activePreview = null;
    _activePreviewGen = 0;
  }

  Future<List<bool>> _pauseAll() => Future.wait([
    _clients.pauseLessons(useProcessLessons: _useProcessLessons),
    _clients.pausePreviews(),
  ]);

  bool _ownsCaptureGrant(Object token, int gen, int interruptionGen) =>
      !_disposed &&
      !_interrupted &&
      _interruptionGen == interruptionGen &&
      _captureTokens.contains(token) &&
      _captureTokenGens[token] == gen;

  void _releaseCaptureIfMatch(Object token, int gen) {
    if (_captureTokenGens[token] == gen) {
      _captureTokens.remove(token);
      _captureTokenGens.remove(token);
    }
  }

  Future<bool> _unwindCaptureIfIdle({required bool wasActivated}) async {
    if (wasActivated && !_hasAnyOwner && !_disposed) {
      await _session.setActive(false);
      _sessionActive = false;
    } else if (wasActivated) {
      _sessionActive = true;
    }
    if (!_disposed && _captureTokens.isEmpty && !_playbackConfigured) {
      await _session.configurePlayback();
      _playbackConfigured = true;
    }
    return false;
  }

  /// Acquires exclusive recording focus, invalidating pending playback grants
  /// and returning `false` if OS activation is denied.
  Future<bool> beginCapture(Object token) async {
    if (_disposed || _interrupted) return false;
    _ensureListening();
    final gen = ++_focusGen;
    final interruptionGen = _interruptionGen;
    _captureTokens.add(token);
    _captureTokenGens[token] = gen;
    _clients.clearInterrupted();
    _clearPlaybackOwners();
    final pauseResults = await _pauseAll();
    if (pauseResults.any((ok) => !ok) ||
        !_ownsCaptureGrant(token, gen, interruptionGen)) {
      _releaseCaptureIfMatch(token, gen);
      return false;
    }
    final granted = await _enqueueSession<bool>(() async {
      if (!_ownsCaptureGrant(token, gen, interruptionGen)) {
        _releaseCaptureIfMatch(token, gen);
        return _sessionActive
            ? _unwindCaptureIfIdle(wasActivated: true)
            : false;
      }
      if (_sessionActive && !_playbackConfigured) return true;
      _playbackConfigured = false;
      await _session.configureRecording();
      if (!_ownsCaptureGrant(token, gen, interruptionGen)) {
        _releaseCaptureIfMatch(token, gen);
        return _unwindCaptureIfIdle(wasActivated: false);
      }
      final ok = await _session.setActive(true);
      if (!ok || !_ownsCaptureGrant(token, gen, interruptionGen)) {
        _releaseCaptureIfMatch(token, gen);
        if (!ok) _sessionActive = false;
        return _unwindCaptureIfIdle(wasActivated: ok);
      }
      _sessionActive = true;
      return true;
    }, onError: false);
    if (!granted || !_ownsCaptureGrant(token, gen, interruptionGen)) {
      _releaseCaptureIfMatch(token, gen);
      if (granted) {
        unawaited(
          _enqueueSession<void>(
            () => _unwindCaptureIfIdle(wasActivated: true),
            onError: null,
          ),
        );
      }
      return false;
    }
    return true;
  }

  /// Releases recording focus for [token] and restores playback configuration
  /// once no captures remain active.
  Future<void> endCapture(Object token) async {
    _captureTokenGens.remove(token);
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

  void _clearTokenState(Object token) => _releasePlayback(token);

  void _releasePlayback(Object token, {bool? isLesson}) {
    var cleared = false;
    if (isLesson != false && identical(_activeLesson, token)) {
      _activeLesson = null;
      _activeLessonGen = 0;
      cleared = true;
    }
    if (isLesson != true && identical(_activePreview, token)) {
      _activePreview = null;
      _activePreviewGen = 0;
      cleared = true;
    }
    if (cleared) _focusGen++;
    if (isLesson != false) _clients.interruptedLessons.remove(token);
    if (isLesson != true) _clients.interruptedPreviews.remove(token);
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
      _clients.recordInterrupted(
        useProcessLessons: _useProcessLessons,
        activeLesson: _activeLesson,
        activePreview: _activePreview,
      );
      _interrupted = true;
      _focusGen++;
      _interruptionGen++;
      _clearPlaybackOwners();
      await _pauseAll();
      return;
    }
    _interrupted = false;
    final lessonsToResume = List<Object>.of(_clients.interruptedLessons);
    final previewsToResume = List<Object>.of(_clients.interruptedPreviews);
    _clients.clearInterrupted();
    if (event.type != AudioInterruptionType.pause || isCapturing) return;
    await _clients.resumeClients(
      lessonsToResume: lessonsToResume,
      previewsToResume: previewsToResume,
      useProcessLessons: _useProcessLessons,
    );
  }

  Future<void> _handleBecomingNoisy() async {
    if (_disposed) return;
    _focusGen++;
    _clients.clearInterrupted();
    _clearPlaybackOwners();
    await _pauseAll();
    _scheduleDeactivateIfIdle();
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
    _clients.clearAll();
    _captureTokens.clear();
    _captureTokenGens.clear();
    _clearPlaybackOwners();
    _interrupted = false;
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
