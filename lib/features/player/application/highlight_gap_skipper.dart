/// Single-flight gap-skipping playback coordinator for active highlight groups
/// in Listen mode.
library;

import 'package:enjoy_player/core/application/single_flight_gate.dart';
import 'package:enjoy_player/features/player/application/player_engine.dart';
import 'package:enjoy_player/features/player/domain/echo_window.dart';
import 'package:enjoy_player/features/player/domain/playback_session.dart';
import 'package:enjoy_player/features/transcript/application/media_highlights_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

sealed class HighlightPlaybackDecision {
  const HighlightPlaybackDecision();
}

final class HighlightOk extends HighlightPlaybackDecision {
  const HighlightOk();
}

final class HighlightSkipToSegment extends HighlightPlaybackDecision {
  const HighlightSkipToSegment({
    required this.nextGroupIndex,
    required this.startSeconds,
  });

  final int nextGroupIndex;
  final double startSeconds;
}

final class HighlightPauseAtEnd extends HighlightPlaybackDecision {
  const HighlightPauseAtEnd();
}

HighlightPlaybackDecision decideHighlightPlayback({
  required List<MediaHighlightSegment> segments,
  required int activeGroupIndex,
  required double positionSeconds,
  required double? prevPositionSeconds,
  required bool isPlaying,
  required bool pausedAtLastEnd,
}) {
  if (!isPlaying ||
      segments.isEmpty ||
      activeGroupIndex < 0 ||
      activeGroupIndex >= segments.length) {
    return const HighlightOk();
  }
  final current = segments[activeGroupIndex];
  if (positionSeconds < current.endSeconds) {
    return const HighlightOk();
  }
  final crossedEnd =
      prevPositionSeconds != null && prevPositionSeconds < current.endSeconds;
  if (!crossedEnd) {
    return const HighlightOk();
  }
  if (activeGroupIndex < segments.length - 1) {
    final nextIndex = activeGroupIndex + 1;
    return HighlightSkipToSegment(
      nextGroupIndex: nextIndex,
      startSeconds: segments[nextIndex].startSeconds,
    );
  }
  if (pausedAtLastEnd) {
    return const HighlightOk();
  }
  return const HighlightPauseAtEnd();
}

class HighlightGapSkipper {
  HighlightGapSkipper({
    required this.ref,
    required this.getEngine,
    required this.getSession,
  });

  final Ref ref;
  final PlayerEngine Function() getEngine;
  final PlaybackSession? Function() getSession;
  final SingleFlightGate _gate = SingleFlightGate();

  double? _prevPositionSeconds;
  bool _pausedAtLastEnd = false;

  void reset() {
    _gate.cancel();
    _prevPositionSeconds = null;
    _pausedAtLastEnd = false;
  }

  void onManualSeek(double targetSeconds, {bool syncGroup = true}) {
    _gate.cancel();
    _prevPositionSeconds = targetSeconds;
    _pausedAtLastEnd = false;
    if (!syncGroup) return;
    final mediaId = getSession()?.mediaId;
    if (mediaId == null) return;
    final provider = mediaHighlightsCtrlProvider(mediaId);
    if (!ref.read(provider.exists)) return;
    final state = ref.read(provider);
    if (!state.isFilterActive) return;
    ref.read(provider.notifier).syncGroupForTime(targetSeconds);
  }

  MediaHighlightsState? _activeState() {
    final mediaId = getSession()?.mediaId;
    if (mediaId == null) return null;
    final provider = mediaHighlightsCtrlProvider(mediaId);
    if (!ref.read(provider.exists)) return null;
    final state = ref.read(provider);
    return state.isFilterActive ? state : null;
  }

  bool needsEnforcement(double positionSeconds, {bool? isPlaying}) {
    if (_gate.inFlight) return false;
    final state = _activeState();
    if (state == null) {
      _prevPositionSeconds = null;
      _pausedAtLastEnd = false;
      return false;
    }
    final playing = isPlaying ?? getEngine().transportSnapshot.playing;
    final decision = decideHighlightPlayback(
      segments: state.segments,
      activeGroupIndex: state.activeGroupIndex,
      positionSeconds: positionSeconds,
      prevPositionSeconds: _prevPositionSeconds,
      isPlaying: playing,
      pausedAtLastEnd: _pausedAtLastEnd,
    );
    if (decision is HighlightOk) {
      _prevPositionSeconds = positionSeconds;
      if (positionSeconds < (state.activeSegment?.endSeconds ?? 0)) {
        _pausedAtLastEnd = false;
      }
      return false;
    }
    return true;
  }

  Future<void> enforceTick(double positionSeconds, {bool? isPlaying}) async {
    if (_gate.inFlight) return;
    final mediaId = getSession()?.mediaId;
    if (mediaId == null) return;
    final state = _activeState();
    if (state == null) return;
    final playing = isPlaying ?? getEngine().transportSnapshot.playing;
    final decision = decideHighlightPlayback(
      segments: state.segments,
      activeGroupIndex: state.activeGroupIndex,
      positionSeconds: positionSeconds,
      prevPositionSeconds: _prevPositionSeconds,
      isPlaying: playing,
      pausedAtLastEnd: _pausedAtLastEnd,
    );
    if (decision is HighlightOk) {
      _prevPositionSeconds = positionSeconds;
      return;
    }
    final epoch = _gate.generation;
    await _gate.run(_applyDecision(mediaId, decision, positionSeconds, epoch));
  }

  Future<void> _applyDecision(
    String mediaId,
    HighlightPlaybackDecision decision,
    double positionSeconds,
    int epoch,
  ) async {
    if (_gate.isStale(epoch)) return;
    switch (decision) {
      case HighlightOk():
        return;
      case HighlightSkipToSegment(:final nextGroupIndex, :final startSeconds):
        _pausedAtLastEnd = false;
        _prevPositionSeconds = startSeconds;
        ref
            .read(mediaHighlightsCtrlProvider(mediaId).notifier)
            .selectGroup(nextGroupIndex);
        await getEngine().seek(durationFromSeconds(startSeconds));
      case HighlightPauseAtEnd():
        _pausedAtLastEnd = true;
        _prevPositionSeconds = positionSeconds;
        await getEngine().pause();
    }
  }
}
