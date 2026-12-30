/// Bounded startup frame-stall detector for the Linux embedded-browser
/// texture pipeline (ADR-0098).
///
/// Samples luminance pairs only during initial live playback startup and stops
/// permanently once either frame liveness is confirmed, a stall verdict fires,
/// or [maxProbeAttempts] is exhausted — avoiding steady-state UI-thread GPU
/// readbacks.
library;

import 'dart:async';

import 'package:flutter/foundation.dart' show TargetPlatform;

/// One luminance snapshot of the video stage (0..1 scales).
typedef FrameSample = ({double mean, double deviation});

typedef FrameSampleProvider = Future<FrameSample?> Function();

class YoutubeFrameWatchdog {
  YoutubeFrameWatchdog({
    required FrameSampleProvider sampleProvider,
    required bool Function() playingCheck,
    required void Function() stalledCallback,
    this.pairInterval = const Duration(milliseconds: 900),
    this.requiredHealthyPairs = 3,
    this.requiredStalledPairs = 3,
    this.maxProbeAttempts = 10,
    this.blackMeanThreshold = 0.06,
    this.pairDriftThreshold = 0.01,
    Future<void> Function(Duration delay)? sleepFn,
  }) : _luminanceSampler = sampleProvider,
       _isPlayingLive = playingCheck,
       _onStallVerdict = stalledCallback,
       _pacer = sleepFn;

  /// The only platform whose recovery path consumes a verdict (ADR-0098).
  static bool supportedOn(TargetPlatform platform) =>
      platform == TargetPlatform.linux;

  final FrameSampleProvider _luminanceSampler;
  final bool Function() _isPlayingLive;
  final void Function() _onStallVerdict;
  final Duration pairInterval;
  final int requiredHealthyPairs;
  final int requiredStalledPairs;
  final int maxProbeAttempts;
  final double blackMeanThreshold;
  final double pairDriftThreshold;
  final Future<void> Function(Duration delay)? _pacer;

  Timer? _timer;
  int _stalledPairs = 0;
  int _healthyPairs = 0;
  int _probeAttempts = 0;
  bool _verdictFired = false;
  bool _livenessConfirmed = false;
  bool _inTick = false;

  bool get isRunning => _timer != null;

  bool get verdictFired => _verdictFired;

  bool get livenessConfirmed => _livenessConfirmed;

  int get probeAttempts => _probeAttempts;

  void start() {
    if (_verdictFired || _livenessConfirmed || isRunning) return;
    if (_probeAttempts >= maxProbeAttempts) return;
    _stalledPairs = 0;
    _healthyPairs = 0;
    _scheduleNext(pairInterval);
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  void dispose() => stop();

  void _scheduleNext(Duration delay) {
    _timer?.cancel();
    _timer = Timer(delay, () => unawaited(_tick()));
  }

  Future<void> _sleep() =>
      _pacer?.call(pairInterval) ?? Future<void>.delayed(pairInterval);

  Future<void> _tick() async {
    if (_verdictFired || _livenessConfirmed || !isRunning) return;
    if (_inTick || !_isPlayingLive()) {
      _scheduleNext(pairInterval);
      return;
    }
    _inTick = true;
    try {
      _probeAttempts++;
      final first = await _luminanceSampler();
      if (_verdictFired || _livenessConfirmed || !isRunning) return;
      if (first != null) {
        await _sleep();
        if (_verdictFired || _livenessConfirmed || !isRunning) return;
        if (_isPlayingLive()) {
          final second = await _luminanceSampler();
          if (_verdictFired || _livenessConfirmed || !isRunning) return;
          if (second != null) {
            final drift =
                (first.mean - second.mean).abs() +
                (first.deviation - second.deviation).abs();
            final stalledPair =
                first.mean < blackMeanThreshold &&
                second.mean < blackMeanThreshold &&
                drift < pairDriftThreshold;
            if (stalledPair) {
              _stalledPairs++;
              _healthyPairs = 0;
            } else {
              _stalledPairs = 0;
              _healthyPairs++;
            }
          }
        }
      }

      if (_stalledPairs >= requiredStalledPairs) {
        _verdictFired = true;
        stop();
        _onStallVerdict();
        return;
      }
      if (_healthyPairs >= requiredHealthyPairs) {
        _livenessConfirmed = true;
        stop();
        return;
      }
      if (_probeAttempts >= maxProbeAttempts) {
        stop();
        return;
      }
    } finally {
      _inTick = false;
      if (!_verdictFired &&
          !_livenessConfirmed &&
          _probeAttempts < maxProbeAttempts &&
          isRunning) {
        _scheduleNext(pairInterval);
      }
    }
  }
}
