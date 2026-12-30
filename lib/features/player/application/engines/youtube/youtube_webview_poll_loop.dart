/// Event-push position interpolator and fallback health heartbeat for YouTube.
library;

import 'dart:async';

import 'package:flutter/foundation.dart' show visibleForTesting;

import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/features/player/application/engines/youtube/youtube_audible_playback_policy.dart';
import 'package:enjoy_player/features/player/application/engines/youtube/youtube_js_channel.dart';
import 'package:enjoy_player/features/player/application/engines/youtube/youtube_monotonic_clock.dart';
import 'package:enjoy_player/features/player/application/engines/youtube/youtube_play_retry_policy.dart';
import 'package:enjoy_player/features/player/application/engines/youtube/youtube_session.dart';
import 'package:enjoy_player/features/player/application/engines/youtube/youtube_video_event.dart';
import 'package:enjoy_player/features/player/application/engines/youtube/youtube_webview_bridge.dart';
import 'package:enjoy_player/features/player/application/position_buckets.dart';
import 'package:enjoy_player/features/player/domain/transport_decisions.dart';

typedef YoutubePlaybackProgressFn = void Function(Duration position);

typedef YoutubePollFn =
    Future<void> Function({
      required bool disposed,
      required YoutubeJsChannel? channel,
      required void Function({
        required Duration position,
        Duration? newDuration,
        required bool jsPaused,
        required bool jsEnded,
      })
      onResult,
    });

typedef YoutubeRetryPlayFn = Future<void> Function(YoutubeJsChannel? channel);

final _logPoll = logNamed('YouTubeWebViewPollLoop');

/// Drives smooth YouTube position updates from injected `<video>` event pushes
/// plus a pure-Dart monotonic interpolator, keeping a slow fallback heartbeat
/// when pushes are healthy and falling back to [pollTick] when pushes are
/// absent or a pause awaits confirmation.
class YoutubeWebViewPollLoop {
  YoutubeWebViewPollLoop({
    required this.session,
    required this.jsChannel,
    required this.onFirstPlaying,
    this.onPlaybackProgress,
    this.pollTick = YoutubeAudiblePlaybackPolicy.pollTick,
    this.pausedPollBackoff = defaultPausedPollBackoff,
    this.quietPollBackoff = defaultQuietPollBackoff,
    this.quietEscalationAfter = defaultQuietEscalationAfter,
    this.healthyHeartbeatInterval = defaultHealthyHeartbeatInterval,
    this.pushStaleAfter = defaultPushStaleAfter,
    this.interpolationInterval = defaultInterpolationInterval,
    MonotonicClock? clock,
    YoutubePollFn? pollFn,
    YoutubeRetryPlayFn? retryPlay,
  }) : clock = clock ?? StopwatchClock(),
       pollFn = pollFn ?? YoutubeWebViewBridge.poll,
       retryPlay =
           retryPlay ??
           ((channel) async {
             await YoutubeWebViewBridge.refocusWindow(channel);
             await YoutubeWebViewBridge.playWhenReady(channel);
           });

  static const Duration defaultPausedPollBackoff = Duration(seconds: 1);
  static const Duration defaultQuietPollBackoff = Duration(seconds: 30);
  static const Duration defaultQuietEscalationAfter = Duration(minutes: 2);
  static const Duration defaultHealthyHeartbeatInterval = Duration(seconds: 5);
  static const Duration defaultPushStaleAfter = Duration(seconds: 4);
  static const Duration defaultInterpolationInterval = Duration(
    milliseconds: kPositionBucketKaraokeMs,
  );

  final YoutubeSession session;
  final YoutubeJsChannel? Function() jsChannel;
  final YoutubeFirstPlayingFn onFirstPlaying;
  final YoutubePlaybackProgressFn? onPlaybackProgress;
  final YoutubePollFn pollFn;
  final YoutubeRetryPlayFn retryPlay;
  final Duration pollTick;
  final Duration pausedPollBackoff;
  final Duration quietPollBackoff;
  final Duration quietEscalationAfter;
  final Duration healthyHeartbeatInterval;
  final Duration pushStaleAfter;
  final Duration interpolationInterval;
  final MonotonicClock clock;

  Timer? _pollTimer;
  Timer? _pollKickTimer;
  Timer? _interpolationTimer;
  bool _pollInFlight = false;
  bool _pauseConfirmed = false;
  bool _pauseQuiet = false;
  bool _pauseConfirmationActive = false;
  Duration? _quietSince;
  Duration _lastReadPosition = Duration.zero;
  Duration? _lastPushAt;
  Duration _anchorPosition = Duration.zero;
  Duration? _anchorClock;
  double _playbackRate = 1.0;

  bool get isRunning => _pollTimer != null;

  @visibleForTesting
  bool get isInterpolating => _interpolationTimer != null;

  @visibleForTesting
  bool get hasFreshPush => _isPushFresh();

  @visibleForTesting
  double get playbackRate => _playbackRate;

  bool _isPushFresh() {
    final last = _lastPushAt;
    if (last == null) return false;
    return clock.now() - last < pushStaleAfter;
  }

  void scheduleKick() {
    _pollKickTimer?.cancel();
    _pollKickTimer = Timer(const Duration(milliseconds: 500), () {
      _pollKickTimer = null;
      if (!session.disposed) start();
    });
  }

  void start() {
    _pauseConfirmed = false;
    _pauseQuiet = false;
    _pauseConfirmationActive = false;
    _quietSince = null;
    session.resetPauseStreak();
    _pollTimer?.cancel();
    _scheduleNext();
  }

  void stop() {
    _pollTimer?.cancel();
    _pollTimer = null;
    _pollKickTimer?.cancel();
    _pollKickTimer = null;
    stopInterpolation();
  }

  void stopInterpolation() {
    _interpolationTimer?.cancel();
    _interpolationTimer = null;
    _anchorClock = null;
  }

  Duration _currentInterpolatedPosition() {
    final anchorAt = _anchorClock;
    if (anchorAt == null) return _anchorPosition;
    final elapsedUs = (clock.now() - anchorAt).inMicroseconds;
    if (elapsedUs <= 0) return _anchorPosition;
    final deltaUs = (elapsedUs * _playbackRate).round();
    final raw = _anchorPosition + Duration(microseconds: deltaUs);
    final dur = session.lastDuration;
    if (dur > Duration.zero && raw > dur) return dur;
    return raw < Duration.zero ? Duration.zero : raw;
  }

  void _startInterpolation(Duration anchorPosition) {
    _anchorPosition = anchorPosition;
    _anchorClock = clock.now();
    if (_interpolationTimer != null) return;
    if (session.disposed ||
        !session.playing ||
        session.buffering ||
        session.playbackCompleted) {
      return;
    }
    _interpolationTimer = Timer.periodic(interpolationInterval, (_) {
      if (session.disposed ||
          !session.playing ||
          session.buffering ||
          session.playbackCompleted) {
        stopInterpolation();
        return;
      }
      session.emitPosition(_currentInterpolatedPosition());
    });
  }

  /// Applies an authoritative state snapshot pushed from the page script.
  void notePushState({
    required Duration position,
    Duration? newDuration,
    required double playbackRate,
    required bool jsPaused,
    required bool jsEnded,
    bool isAuthoritativeProgress = true,
  }) {
    if (session.disposed) return;
    _lastPushAt = clock.now();
    if (playbackRate.isFinite && playbackRate > 0) {
      _playbackRate = playbackRate;
    }
    _anchorPosition = position;
    _lastReadPosition = position;
    session.emitPosition(position);
    if (newDuration != null &&
        newDuration > Duration.zero &&
        newDuration != session.lastDuration) {
      session.emitDuration(newDuration);
    }

    if (jsEnded) {
      stopInterpolation();
      _pauseConfirmationActive = false;
      session.noteEnded();
      stop();
      return;
    }

    if (jsPaused) {
      stopInterpolation();
      if (session.playing) {
        _pauseConfirmationActive = true;
        _armTimerForCurrentState();
      }
      return;
    }

    _pauseConfirmationActive = false;
    _pauseConfirmed = false;
    _pauseQuiet = false;
    _quietSince = null;
    if (isAuthoritativeProgress) {
      onPlaybackProgress?.call(position);
    }
    session.notePlayingConfirmed();
    onFirstPlaying();
    if (!session.buffering) {
      _startInterpolation(position);
    }
    _armTimerForCurrentState();
  }

  /// Stops interpolation on DOM `pause` and arms fast pause confirmation.
  void notePauseEvent() {
    stopInterpolation();
    if (session.disposed || session.playbackCompleted) return;
    if (!_pauseConfirmed) {
      _pauseConfirmationActive = true;
      _armTimerForCurrentState();
    }
  }

  /// Stops interpolation while buffering and resumes when data returns.
  void noteBuffering(bool buffering) {
    if (buffering) {
      stopInterpolation();
    } else if (!session.disposed &&
        session.playing &&
        !session.playbackCompleted &&
        _isPushFresh()) {
      _startInterpolation(session.lastPosition);
    }
  }

  /// Stops interpolation across a seek and anchors at [position] when provided.
  void noteSeeking(Duration? position) {
    stopInterpolation();
    if (position != null) {
      _anchorPosition = position;
      session.emitPosition(position);
    }
  }

  /// Re-anchors the interpolator with a new playback rate without a bridge read.
  void noteRateChange(double rate) {
    if (!rate.isFinite || rate <= 0) return;
    final current = _interpolationTimer != null
        ? _currentInterpolatedPosition()
        : session.lastPosition;
    _playbackRate = rate;
    _anchorPosition = current;
    if (_interpolationTimer != null) {
      _anchorClock = clock.now();
    }
  }

  void _armTimerForCurrentState() {
    _pollTimer?.cancel();
    _scheduleNext();
  }

  Duration _nextDelay() {
    if (_pauseConfirmationActive) return pollTick;
    if (_pauseConfirmed && _pauseQuiet) {
      final quietSince = _quietSince;
      if (quietSince == null) return pausedPollBackoff;
      final quietFor = clock.now() - quietSince;
      return quietFor >= quietEscalationAfter
          ? quietPollBackoff
          : pausedPollBackoff;
    }
    if (_isPushFresh()) return healthyHeartbeatInterval;
    return pollTick;
  }

  void _notePauseQuiet({required bool positionMoved}) {
    _pauseQuiet = !positionMoved;
    if (_pauseQuiet) {
      _quietSince ??= clock.now();
    } else {
      _quietSince = null;
    }
  }

  void _scheduleNext() {
    _pollTimer = Timer(_nextDelay(), _onTick);
  }

  void _onTick() {
    if (!_pauseConfirmationActive && _isPushFresh()) {
      _scheduleNext();
      return;
    }
    _scheduleNext();
    unawaited(_tick());
  }

  void _applySample({
    required Duration position,
    Duration? newDuration,
    required bool jsPaused,
    required bool jsEnded,
  }) {
    if (session.disposed) return;
    session.emitPosition(position);
    final positionMoved = position != _lastReadPosition;
    _lastReadPosition = position;
    if (newDuration != null &&
        newDuration > Duration.zero &&
        newDuration != session.lastDuration) {
      session.emitDuration(newDuration);
    }
    if (!jsPaused && !jsEnded) {
      onPlaybackProgress?.call(position);
    }
    final transition = decidePollTransition(
      jsEnded: jsEnded,
      jsPaused: jsPaused,
      playing: session.playing,
      pausedPollStreak: session.pausedPollStreak,
      pauseConfirmThreshold: YoutubeSession.pauseConfirmPollTicks,
      playbackCompleted: session.playbackCompleted,
    );
    switch (transition) {
      case MediaJustEnded():
        stopInterpolation();
        _pauseConfirmationActive = false;
        session.noteEnded();
        stop();
      case PauseStreaking(:final confirmed, :final newStreak):
        stopInterpolation();
        session.notePauseStreak(newStreak);
        if (confirmed) {
          _pauseConfirmationActive = false;
          _pauseConfirmed = true;
          _notePauseQuiet(positionMoved: positionMoved);
          final immediate = session.isImmediatePause();
          final retry = session.playRetry.decideConfirmedPause(
            immediate: immediate,
            disposed: session.disposed,
            playbackCompleted: session.playbackCompleted,
          );
          _logPoll.fine(
            'youtube pause confirmed vid=${session.videoId} '
            'positionMs=${position.inMilliseconds} '
            'immediate=$immediate '
            'explicitPlay=${session.explicitPlayAttempted}',
          );
          if (immediate) {
            _logPoll.info(
              'youtube immediate pause vid=${session.videoId} '
              'positionMs=${position.inMilliseconds}',
            );
          }
          session.notePauseConfirmed();
          switch (retry) {
            case RetryPlayOnce():
              session.clearUserPlayInFlight();
              session.noteAutoPlayRetry();
              _logPoll.info(
                'youtube immediate pause retry vid=${session.videoId}',
              );
              unawaited(
                retryPlay(jsChannel()).catchError((
                  Object error,
                  StackTrace stackTrace,
                ) {
                  _logPoll.warning(
                    'youtube immediate pause retry failed '
                    'vid=${session.videoId}',
                    error,
                    stackTrace,
                  );
                }),
              );
            case SurfacePause():
              if (immediate || session.explicitPlayAttempted) {
                session.scheduleRecoveryHint();
              }
          }
        }
      case PollPlaying():
        session.notePlayingConfirmed();
        onFirstPlaying();
        if (session.buffering) {
          session.emitBuffering(false);
        }
        _pauseConfirmationActive = false;
        _pauseConfirmed = false;
        _pauseQuiet = false;
        _quietSince = null;
      case PollIdleTick():
        session.resetPauseStreak();
        if (_pauseConfirmed) {
          _pauseConfirmationActive = false;
          _notePauseQuiet(positionMoved: positionMoved);
        }
    }
  }

  Future<void> _tick() async {
    if (_pollInFlight) return;
    _pollInFlight = true;
    try {
      await pollFn(
        disposed: session.disposed,
        channel: jsChannel(),
        onResult: _applySample,
      );
    } finally {
      _pollInFlight = false;
    }
  }
}
