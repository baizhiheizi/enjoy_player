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
      _processActive?._releasePlayback(token);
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
  final AudioFocusOwnerState _owners = AudioFocusOwnerState();

  StreamSubscription<AudioInterruptionEvent>? _interruptionSub;
  StreamSubscription<void>? _noisySub;
  bool _listening = false;
  bool _disposed = false;
  bool _useProcessLessons = false;
  bool _playbackConfigured = false;
  bool _sessionActive = false;
  Future<void> _sessionTail = Future<void>.value();

  /// Whether a microphone capture currently owns exclusive focus.
  bool get isCapturing => _owners.isCapturing;

  /// Whether [token] still holds a valid playback grant outside capture and
  /// active OS interruptions.
  bool isPlaybackActive(Object token) =>
      _owners.isPlaybackActive(token, disposed: _disposed);

  /// Registers a lesson player with this coordinator; returns an unregister fn.
  void Function() registerLesson(
    Object token,
    AudioFocusClientCallbacks callbacks,
  ) {
    _clients.lessons[token] = callbacks;
    return () {
      _clients.lessons.remove(token);
      _releasePlayback(token);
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
      _releasePlayback(token);
    };
  }

  /// Requests focus for lesson playback, returning `false` if capture is active
  /// or OS focus activation is denied/superseded.
  Future<bool> beginLesson(Object token) =>
      _beginPlayback(token: token, isLesson: true);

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

  void _restorePlaybackIfRegistered(ActivePlaybackSnapshot prev) {
    if (!_clients.hasActiveOwner(prev, useProcessLessons: _useProcessLessons)) {
      _scheduleDeactivateIfIdle();
      return;
    }
    _owners.restorePlayback(prev);
  }

  Future<bool> _beginPlayback({
    required Object token,
    required bool isLesson,
  }) async {
    if (_disposed || isCapturing || _owners.interrupted) return false;
    _ensureListening();
    final prev = _owners.snapshotPlayback();
    final prevToken = prev.token;
    _owners.handoffPrevOwner = prevToken;
    final gen = ++_owners.focusGen;
    _clients.clearInterrupted();
    _owners.claimPlayback(token, isLesson: isLesson, gen: gen);
    final pauseResults = await Future.wait([
      _clients.pauseLessons(
        useProcessLessons: _useProcessLessons,
        except: isLesson ? token : null,
      ),
      _clients.pausePreviews(except: isLesson ? null : token),
    ]);
    bool owns() => _owners.ownsPlaybackGrant(
      token,
      isLesson: isLesson,
      gen: gen,
      disposed: _disposed,
    );
    final isCurrent = owns();
    final canRestore =
        isCurrent &&
        prevToken != null &&
        identical(_owners.handoffPrevOwner, prevToken);
    if (isCurrent && identical(_owners.handoffPrevOwner, prevToken)) {
      _owners.handoffPrevOwner = null;
    }
    if (pauseResults.any((ok) => !ok) || !isCurrent) {
      _owners.releaseOwnerIfMatch(token, isLesson: isLesson, gen: gen);
      if (pauseResults.any((ok) => !ok) && canRestore) {
        _restorePlaybackIfRegistered(prev);
      } else {
        _scheduleDeactivateIfIdle();
      }
      return false;
    }
    final granted = await _enqueueSession<bool>(() async {
      if (!owns()) return false;
      if (!_playbackConfigured) {
        await _session.configurePlayback();
        _playbackConfigured = true;
      }
      if (!owns()) return false;
      final ok = await _session.setActive(true);
      if (!ok || !owns()) {
        if (ok && !_owners.hasAnyOwner && !_disposed) {
          await _session.setActive(false);
          _sessionActive = false;
        } else if (ok) {
          _sessionActive = true;
        }
        return false;
      }
      _sessionActive = true;
      return true;
    }, onError: false);
    if (!granted || !owns()) {
      _owners.releaseOwnerIfMatch(token, isLesson: isLesson, gen: gen);
      _scheduleDeactivateIfIdle();
      return false;
    }
    return true;
  }

  Future<List<bool>> _pauseAll() => Future.wait([
    _clients.pauseLessons(useProcessLessons: _useProcessLessons),
    _clients.pausePreviews(),
  ]);

  Future<bool> _unwindCaptureIfIdle({required bool wasActivated}) async {
    if (wasActivated && !_owners.hasAnyOwner && !_disposed) {
      await _session.setActive(false);
      _sessionActive = false;
    } else if (wasActivated) {
      _sessionActive = true;
    }
    if (!_disposed && _owners.captureTokens.isEmpty && !_playbackConfigured) {
      await _session.configurePlayback();
      _playbackConfigured = true;
    }
    return false;
  }

  /// Acquires exclusive recording focus, invalidating pending playback grants
  /// and returning `false` if OS activation is denied.
  Future<bool> beginCapture(Object token) async {
    if (_disposed || _owners.interrupted) return false;
    _ensureListening();
    final prev = _owners.snapshotPlayback();
    final prevToken = prev.token;
    _owners.handoffPrevOwner = prevToken;
    final gen = ++_owners.focusGen;
    final interruptionGen = _owners.interruptionGen;
    _owners.captureTokens.add(token);
    _owners.captureTokenGens[token] = gen;
    _clients.clearInterrupted();
    _owners.clearPlaybackOwners();
    final pauseResults = await _pauseAll();
    bool owns() => _owners.ownsCaptureGrant(
      token,
      gen,
      interruptionGen,
      disposed: _disposed,
    );
    final isCurrent = owns();
    final canRestore =
        isCurrent &&
        _owners.captureTokens.length == 1 &&
        gen == _owners.focusGen &&
        prevToken != null &&
        identical(_owners.handoffPrevOwner, prevToken);
    if (isCurrent && identical(_owners.handoffPrevOwner, prevToken)) {
      _owners.handoffPrevOwner = null;
    }
    if (pauseResults.any((ok) => !ok) || !isCurrent) {
      _owners.releaseCaptureIfMatch(token, gen);
      if (pauseResults.any((ok) => !ok) && canRestore) {
        _restorePlaybackIfRegistered(prev);
      } else {
        _scheduleDeactivateIfIdle();
      }
      return false;
    }
    final granted = await _enqueueSession<bool>(() async {
      if (!owns()) {
        _owners.releaseCaptureIfMatch(token, gen);
        return _sessionActive
            ? _unwindCaptureIfIdle(wasActivated: true)
            : false;
      }
      if (_sessionActive && !_playbackConfigured) return true;
      _playbackConfigured = false;
      await _session.configureRecording();
      if (!owns()) {
        _owners.releaseCaptureIfMatch(token, gen);
        return _unwindCaptureIfIdle(wasActivated: false);
      }
      final ok = await _session.setActive(true);
      if (!ok || !owns()) {
        _owners.releaseCaptureIfMatch(token, gen);
        if (!ok) _sessionActive = false;
        return _unwindCaptureIfIdle(wasActivated: ok);
      }
      _sessionActive = true;
      return true;
    }, onError: false);
    if (!granted || !owns()) {
      _owners.releaseCaptureIfMatch(token, gen);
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
    _owners.captureTokenGens.remove(token);
    if (!_owners.captureTokens.remove(token)) return;
    if (_owners.captureTokens.isNotEmpty) return;
    await _enqueueSession<void>(() async {
      if (_disposed || _owners.captureTokens.isNotEmpty) return;
      if (_sessionActive) {
        await _session.setActive(false);
        _sessionActive = false;
      }
      await _session.configurePlayback();
      _playbackConfigured = true;
    }, onError: null);
  }

  void _scheduleDeactivateIfIdle() {
    if (_disposed || _owners.hasAnyOwner || !_sessionActive) return;
    unawaited(
      _enqueueSession<void>(() async {
        if (_disposed || _owners.hasAnyOwner || !_sessionActive) return;
        await _session.setActive(false);
        _sessionActive = false;
      }, onError: null),
    );
  }

  void _releasePlayback(Object token, {bool? isLesson}) {
    _owners.clearToken(token, isLesson: isLesson);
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
        activeLesson: _owners.activeLesson,
        activePreview: _owners.activePreview,
      );
      _owners.interrupted = true;
      _owners.focusGen++;
      _owners.interruptionGen++;
      _owners.clearPlaybackOwners();
      await _pauseAll();
      return;
    }
    _owners.interrupted = false;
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
    _owners.focusGen++;
    _clients.clearInterrupted();
    _owners.clearPlaybackOwners();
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
    _owners.focusGen++;
    _detachAsProcessActive();
    _clients.clearAll();
    _owners.resetAll();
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
