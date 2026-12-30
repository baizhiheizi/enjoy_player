/// Cross-engine audio focus, interruption, and capture-session coordinator.
library;

import 'dart:async';

import 'package:audio_session/audio_session.dart';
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
    : _session = sessionAdapter ?? PlatformAudioSessionAdapter();

  static AudioFocusCoordinator? _processActive;
  static final Map<Object, AudioFocusClientCallbacks> _processLessons =
      <Object, AudioFocusClientCallbacks>{};

  /// Active process coordinator bound by [audioFocusCoordinatorProvider].
  static AudioFocusCoordinator? get processActive => _processActive;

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
  Future<void> _sessionTail = Future<void>.value();

  /// Whether a microphone capture currently owns exclusive focus.
  bool get isCapturing => _captureTokens.isNotEmpty;

  Map<Object, AudioFocusClientCallbacks> get _effectiveLessons =>
      _useProcessLessons ? {..._processLessons, ..._lessons} : _lessons;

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

  /// Requests focus for lesson playback, pausing active previews.
  Future<void> beginLesson(Object token) async {
    if (_disposed) return;
    _ensureListening();
    _interruptedLessons.remove(token);
    _interruptedPreviews.clear();
    _activeLesson = token;
    _activePreview = null;
    await _pauseAllPreviews();
    await _pauseOtherLessons(except: token);
    if (!isCapturing) {
      await _enqueueSession(() async {
        if (_disposed || isCapturing) return;
        if (!_playbackConfigured) {
          await _session.configurePlayback();
          _playbackConfigured = true;
        }
        await _session.setActive(true);
      });
    }
  }

  /// Releases focus held by lesson [token] when paused, stopped, or completed.
  void releaseLesson(Object token) {
    if (_activeLesson == token) _activeLesson = null;
    _interruptedLessons.remove(token);
  }

  /// Requests focus for preview playback, pausing lesson and other previews.
  Future<void> beginPreview(Object token) async {
    if (_disposed) return;
    _ensureListening();
    _interruptedPreviews.remove(token);
    _interruptedLessons.clear();
    _activePreview = token;
    _activeLesson = null;
    await _pauseAllLessons();
    await _pauseOtherPreviews(except: token);
    if (!isCapturing) {
      await _enqueueSession(() async {
        if (_disposed || isCapturing) return;
        if (!_playbackConfigured) {
          await _session.configurePlayback();
          _playbackConfigured = true;
        }
        await _session.setActive(true);
      });
    }
  }

  /// Releases focus held by preview [token] when paused, stopped, or completed.
  void releasePreview(Object token) {
    if (_activePreview == token) _activePreview = null;
    _interruptedPreviews.remove(token);
  }

  /// Acquires exclusive recording focus, pausing lesson and preview playback.
  Future<void> beginCapture(Object token) async {
    if (_disposed) return;
    _ensureListening();
    final firstCapture = _captureTokens.isEmpty;
    _captureTokens.add(token);
    _interruptedLessons.clear();
    _interruptedPreviews.clear();
    _activeLesson = null;
    _activePreview = null;
    await Future.wait([_pauseAllLessons(), _pauseAllPreviews()]);
    if (!firstCapture) return;
    await _enqueueSession(() async {
      if (_disposed || _captureTokens.isEmpty) return;
      _playbackConfigured = false;
      await _session.configureRecording();
      await _session.setActive(true);
    });
  }

  /// Releases recording focus for [token] and restores playback configuration
  /// once no captures remain active.
  Future<void> endCapture(Object token) async {
    if (!_captureTokens.remove(token)) return;
    if (_captureTokens.isNotEmpty) return;
    await _enqueueSession(() async {
      if (_disposed || _captureTokens.isNotEmpty) return;
      await _session.setActive(false);
      await _session.configurePlayback();
      _playbackConfigured = true;
    });
  }

  void _clearTokenState(Object token) {
    if (_activeLesson == token) _activeLesson = null;
    if (_activePreview == token) _activePreview = null;
    _interruptedLessons.remove(token);
    _interruptedPreviews.remove(token);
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
  }

  void _recordInterruptedClients() {
    _interruptedLessons.clear();
    _interruptedPreviews.clear();
    final lessons = _effectiveLessons;
    for (final entry in lessons.entries) {
      final playing = entry.value.isPlaying?.call() ?? false;
      if (playing || _activeLesson == entry.key) {
        _interruptedLessons.add(entry.key);
      }
    }
    for (final entry in _previews.entries) {
      final playing = entry.value.isPlaying?.call() ?? false;
      if (playing || _activePreview == entry.key) {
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

  Future<void> _enqueueSession(Future<void> Function() task) {
    final next = _sessionTail.then((_) => task()).catchError((
      Object e,
      StackTrace st,
    ) {
      _log.warning('audio session transition failed', e, st);
    });
    _sessionTail = next;
    return next;
  }

  void _attachAsProcessActive() {
    _useProcessLessons = true;
    _processActive = this;
  }

  void _detachAsProcessActive() {
    _useProcessLessons = false;
    if (identical(_processActive, this)) {
      _processActive = null;
    }
  }

  /// Cancels audio-session listeners and clears registered callbacks.
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _detachAsProcessActive();
    _lessons.clear();
    _previews.clear();
    _captureTokens.clear();
    _interruptedLessons.clear();
    _interruptedPreviews.clear();
    await _interruptionSub?.cancel();
    _interruptionSub = null;
    await _noisySub?.cancel();
    _noisySub = null;
    await _session.dispose();
  }
}

final audioFocusCoordinatorProvider = Provider<AudioFocusCoordinator>((ref) {
  final coordinator = AudioFocusCoordinator().._attachAsProcessActive();
  ref.onDispose(() {
    unawaited(coordinator.dispose());
  });
  return coordinator;
});
