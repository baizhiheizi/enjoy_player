/// Warmed YouTube engine idle lifecycle/eviction and Linux software-GL
/// frame-stall verdict coordination.
library;

import 'dart:async';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:logging/logging.dart';

import 'package:enjoy_player/core/platform/linux_platform_availability.dart';
import 'package:enjoy_player/core/platform/webview_software_gl_marker.dart';
import 'package:enjoy_player/features/player/application/engines/youtube/youtube_player_engine.dart';
import 'package:enjoy_player/features/player/application/player_engine.dart';
import 'package:enjoy_player/features/player/application/player_engine_constants.dart';

class WarmedYoutubeCoordinator {
  WarmedYoutubeCoordinator({
    required this.log,
    required this.hasTestDouble,
    required this.isDisposed,
    required this.hasSession,
    required this.isOpenInFlight,
    required this.getOwnedEngine,
    required this.setOwnedEngine,
    required this.installEngine,
    required this.evictionDelay,
  });

  final Logger log;
  final bool Function() hasTestDouble;
  final bool Function() isDisposed;
  final bool Function() hasSession;
  final bool Function() isOpenInFlight;
  final PlayerEngine? Function() getOwnedEngine;
  final void Function(PlayerEngine? next) setOwnedEngine;
  final void Function(YoutubePlayerEngine engine) installEngine;
  final Duration Function() evictionDelay;

  Timer? _warmedYoutubeEviction;
  bool _softwareGlVerdictRecorded = false;

  void cancelEviction() {
    _warmedYoutubeEviction?.cancel();
    _warmedYoutubeEviction = null;
  }

  void warmYoutubeSurface() {
    if (hasTestDouble()) return;
    final resolved = resolvedYouTubeAvailability;
    if (resolved != null && !resolved.canPlay) return;
    if (isDisposed() || hasSession() || isOpenInFlight()) return;
    if (defaultTargetPlatform != TargetPlatform.linux) {
      _installWarmedYoutubeEngine(const YouTubeAvailable());
      return;
    }
    unawaited(_warmYoutubeSurfaceAfterDecision());
  }

  Future<void> _warmYoutubeSurfaceAfterDecision() async {
    final availability = await resolveYouTubeAvailability();
    if (!availability.canPlay) return;
    if (isDisposed() || hasSession() || isOpenInFlight()) return;
    _installWarmedYoutubeEngine(availability);
  }

  void _installWarmedYoutubeEngine(YouTubeAvailability availability) {
    final owned = getOwnedEngine();
    if (owned != null && owned is YoutubePlayerEngine) {
      owned.warmVideoSurface();
      _scheduleWarmedYoutubeEviction(owned);
      return;
    }
    if (owned != null) {
      return;
    }
    final engine = YoutubePlayerEngine(availability: availability);
    installEngine(engine);
    engine.warmVideoSurface();
    _scheduleWarmedYoutubeEviction(engine);
  }

  /// Records the Linux webview hardware frame-export stall verdict and arms
  /// software GL for the next launch.
  Future<bool> markSoftwareGlStallVerdict() async {
    if (defaultTargetPlatform != TargetPlatform.linux) return false;
    if (isDisposed()) return false;
    if (_softwareGlVerdictRecorded) {
      log.warning('frame stall verdict repeated; software GL already armed');
      return false;
    }
    _softwareGlVerdictRecorded = true;
    final persisted = await markSoftwareGlForNextLaunch();
    log.info(
      'frame stall detected — software GL armed for next launch '
      '(persisted=$persisted)',
    );
    return persisted;
  }

  void _scheduleWarmedYoutubeEviction(YoutubePlayerEngine engine) {
    final delay = evictionDelay();
    _warmedYoutubeEviction?.cancel();
    _warmedYoutubeEviction = Timer(delay, () {
      _warmedYoutubeEviction = null;
      unawaited(_evictWarmedYoutubeEngine(engine, delay));
    });
  }

  Future<void> _evictWarmedYoutubeEngine(
    YoutubePlayerEngine engine,
    Duration delay,
  ) async {
    if (isDisposed() || !identical(getOwnedEngine(), engine)) return;
    if (hasSession() || isOpenInFlight()) return;

    setOwnedEngine(null);
    try {
      await engine.awaitSurfaceDetached().timeout(kEngineSurfaceDetachTimeout);
    } on TimeoutException {
      log.warning(
        'warmed YouTube engine surface detach timed out after '
        '$kEngineSurfaceDetachTimeout; evicting anyway',
      );
    } on Object catch (error, stackTrace) {
      log.warning(
        'warmed YouTube engine surface detach failed; disposing anyway',
        error,
        stackTrace,
      );
    }
    await Future<void>.delayed(kEngineSurfaceSettleDelay);
    try {
      await engine.dispose();
      log.info(
        'evicted warmed YouTube engine after $delay idle without an open',
      );
    } on Object catch (error, stackTrace) {
      log.warning(
        'warmed YouTube engine dispose failed after eviction; '
        'identity slot stays empty',
        error,
        stackTrace,
      );
    }
  }
}
