/// Single-flight coordinator for echo (shadow-reading) playback enforcement.
///
/// Consolidates the two previously uncoordinated enforcement paths (the
/// reactive per-tick correction and the proactive seek clamp) behind one gate
/// so concurrent seeks can't interleave into an audible stutter. Runs the
/// decision on every position event — pause-and-rewind fires within ~50 ms of
/// the segment end instead of up to ~360 ms late under the old 400 ms bucket
/// gate (issue #280, P1/P6/M3).
library;

import 'dart:async';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:enjoy_player/core/application/single_flight_gate.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/data/subtitle/transcript_line.dart';
import 'package:enjoy_player/features/player/application/echo_mode_provider.dart';
import 'package:enjoy_player/features/player/application/echo_window_resolver.dart';
import 'package:enjoy_player/features/player/application/player_engine.dart';
import 'package:enjoy_player/features/player/application/player_engine_constants.dart';
import 'package:enjoy_player/features/player/domain/echo_window.dart';
import 'package:enjoy_player/features/player/domain/playback_session.dart';

final _echoLog = logNamed('EchoEnforcer');

/// Serializes echo enforcement for one open generation.
///
/// Constructed by [PlayerController] with the same collaborators as
/// [PlayerPositionTracker]. Engine mutations (seek / pause) from both
/// [enforceTick] (reactive) and [clampAndSeek] (proactive) flow through one
/// in-flight slot: while one runs, concurrent ticks are dropped and concurrent
/// clamps wait. [reset] must be called on media switch / clear so a pending
/// pause-and-rewind neither seeks a stale engine nor leaves the slot held.
class EchoEnforcer {
  EchoEnforcer({
    required this.ref,
    required this.getEngine,
    required this.getSession,
    required this.getLines,
  });

  final Ref ref;
  final PlayerEngine Function() getEngine;
  final PlaybackSession? Function() getSession;

  /// Cached primary transcript lines for the open media (cheap read of the
  /// `transcriptLinesForMediaProvider` family while a watcher keeps it warm).
  /// Used to re-derive echo window seconds from line indices at enforcement
  /// time so a re-segmented transcript yields fresh boundaries (M4).
  final List<TranscriptLine>? Function() getLines;

  /// Generation + single-flight slot. Bumped by [reset]; in-flight ops capture
  /// the generation at start and bail if it changed, so a media switch
  /// mid-enforcement is a no-op rather than a stray seek on the next media.
  /// While one op holds the slot, concurrent ticks are dropped and concurrent
  /// clamps wait (bounded — see [clampAndSeek]).
  final SingleFlightGate _gate = SingleFlightGate();

  /// Inputs behind the memoized window in [_windowCache]: echo state,
  /// session duration, and transcript list identity (`identical`) so loading
  /// or re-segmenting lines invalidates stale fallback bounds immediately.
  (EchoState, double?, List<TranscriptLine>?)? _windowCacheKey;

  /// Last derived non-override window for [_windowCacheKey].
  EchoWindow? _windowCache;

  int _debugWindowDerivationCount = 0;

  @visibleForTesting
  int get debugWindowDerivationCount => _debugWindowDerivationCount;

  /// Synchronous check used by the raw position listener to skip allocating an
  /// async enforcement closure while playback remains inside the active window.
  bool needsEnforcement(double positionSeconds) {
    if (_gate.inFlight) return false;
    final window = _resolveWindow();
    if (window == null) return false;
    return decideEchoPlaybackTime(positionSeconds, window) is! EchoOk;
  }

  /// Reactive per-tick enforcement. Called on every position event — the
  /// decision is cheap (pure reads), so the segment-end pause fires promptly.
  /// If enforcement is already in flight, this tick is dropped (single-flight):
  /// the in-flight action already corrected playback and the next tick
  /// re-evaluates against the post-correction position.
  Future<void> enforceTick(double positionSeconds) async {
    if (_gate.inFlight) return;
    final window = _resolveWindow();
    if (window == null) return;
    final decision = decideEchoPlaybackTime(positionSeconds, window);
    if (decision is EchoOk) return;
    final epoch = _gate.generation;
    await _gate.run(_applyDecision(decision, epoch));
  }

  /// Proactive seek clamp (user tapped a cue / scrubbed). Clamps the requested
  /// target into the echo window and seeks, serialized against reactive ticks.
  /// Returns the (possibly clamped) target actually sought, or the unclamped
  /// [requestedSeconds] when nothing was sought — a [reset] landed while
  /// waiting, or the in-flight enforcement never settled within [waitTimeout].
  Future<double> clampAndSeek(
    double requestedSeconds, {
    EchoWindow? override,
    Duration waitTimeout = kEngineCommandTimeout,
  }) async {
    final epoch = _gate.generation;
    while (!_gate.isStale(epoch)) {
      final pending = _gate.pending;
      if (pending == null) {
        final window = _resolveWindow(override: override);
        final target = window == null
            ? requestedSeconds
            : clampSeekTimeToEchoWindow(requestedSeconds, window);
        await _gate.run(_seek(target, epoch));
        return target;
      }
      try {
        await pending.timeout(waitTimeout);
      } on TimeoutException {
        _echoLog.warning(
          'echo enforcement still in flight after $waitTimeout '
          '(engine seek wedged?); releasing the slot and skipping the clamp '
          'seek',
        );
        _gate.release(pending);
        return requestedSeconds;
      }
    }
    return requestedSeconds;
  }

  /// Neutralizes any in-flight enforcement and releases the slot. Called on
  /// media switch / clear so a pending pause-and-rewind can't seek a stale
  /// engine or hold the slot forever (which would block all future enforcement).
  void reset() {
    _gate.cancel();
    _windowCacheKey = null;
    _windowCache = null;
  }

  Future<void> _applyDecision(EchoPlaybackDecision decision, int epoch) async {
    if (_gate.isStale(epoch)) return;
    switch (decision) {
      case EchoOk():
        return;
      case EchoClamp(:final timeSeconds):
        await getEngine().seek(durationFromSeconds(timeSeconds));
      case EchoPauseAndRewind(:final timeSeconds):
        await getEngine().pause();
        if (_gate.isStale(epoch)) return;
        await getEngine().seek(durationFromSeconds(timeSeconds));
    }
  }

  Future<void> _seek(double targetSeconds, int epoch) async {
    if (_gate.isStale(epoch)) return;
    await getEngine().seek(durationFromSeconds(targetSeconds));
  }

  /// Resolves the effective echo window. When [override] is given (a freshly
  /// tapped cue) it wins; otherwise the derivation is memoized on echo state,
  /// session duration, and transcript list identity (see [_deriveWindow]).
  EchoWindow? _resolveWindow({EchoWindow? override}) {
    final echo = ref.read(echoModeProvider);
    if (!echo.active) return null;
    final durationSeconds = getSession()?.durationSeconds;

    if (override != null) {
      return _deriveWindow(
        echo,
        durationSeconds: durationSeconds,
        override: override,
      );
    }

    final lines = getLines();
    final cachedKey = _windowCacheKey;
    if (cachedKey != null &&
        cachedKey.$1 == echo &&
        cachedKey.$2 == durationSeconds &&
        identical(cachedKey.$3, lines)) {
      return _windowCache;
    }
    _debugWindowDerivationCount++;
    final window = _deriveWindow(
      echo,
      durationSeconds: durationSeconds,
      lines: lines,
    );
    _windowCacheKey = (echo, durationSeconds, lines);
    _windowCache = window;
    return window;
  }

  /// Derives the effective window: [override] wins; otherwise [echo] is
  /// resolved against the current transcript via [resolveEchoWindow].
  EchoWindow? _deriveWindow(
    EchoState echo, {
    double? durationSeconds,
    List<TranscriptLine>? lines,
    EchoWindow? override,
  }) {
    if (override != null) {
      return normalizeEchoWindow((
        active: true,
        startTimeSeconds: override.start,
        endTimeSeconds: override.end,
        durationSeconds: durationSeconds != null && durationSeconds > 0
            ? durationSeconds
            : null,
      ));
    }

    return resolveEchoWindow(
      echo,
      lines: lines ?? getLines(),
      durationSeconds: durationSeconds,
    );
  }
}
