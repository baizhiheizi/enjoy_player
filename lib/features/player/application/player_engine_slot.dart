/// Unified owner for active [PlayerEngine] resolution, swap choreography,
/// open-in-flight generation tracking, and warmed YouTube eviction.
library;

import 'dart:async';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;

import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/platform/linux_platform_availability.dart';
import 'package:enjoy_player/features/player/application/engines/media_kit/media_kit_player_engine.dart';
import 'package:enjoy_player/features/player/application/engines/youtube/youtube_player_engine.dart';
import 'package:enjoy_player/features/player/application/open_steps.dart';
import 'package:enjoy_player/features/player/application/player_engine.dart';
import 'package:enjoy_player/features/player/application/player_engine_capabilities.dart';
import 'package:enjoy_player/features/player/application/player_engine_constants.dart';
import 'package:enjoy_player/core/media/playable_source.dart';

final _log = logNamed('PlayerEngineSlot');

/// Owns the active [PlayerEngine] slot, swap choreography, and speculative
/// YouTube warming/eviction lifecycle.
class PlayerEngineSlot {
  PlayerEngineSlot({
    required this.bumpRev,
    required this.testDouble,
    required this.allocateDefault,
    required this.isDisposed,
    int Function()? currentOpenGeneration,
    void Function()? abandonPendingOpen,
    bool Function()? hasSession,
    Duration Function()? evictionDelay,
    Future<YouTubeAvailability> Function()? resolveYoutubeAvailability,
  }) : _currentOpenGeneration = currentOpenGeneration ?? (() => 0),
       _abandonPendingOpen = abandonPendingOpen ?? (() {}),
       _hasSession = hasSession ?? (() => false),
       _evictionDelay =
           evictionDelay ?? (() => kWarmedYoutubeSurfaceEvictionDelay),
       _resolveYoutubeAvailability =
           resolveYoutubeAvailability ?? resolveYouTubeAvailability;

  /// Bumps `playerEngineRevProvider` when the owned identity changes.
  final void Function() bumpRev;

  /// Returns the injected test double when overridden, else `null`.
  final PlayerEngine? Function() testDouble;

  /// Allocates the lazy default engine when no test double or owned engine
  /// exists on a non-build transport path.
  final PlayerEngine Function() allocateDefault;

  /// Whether the owning controller has been disposed.
  bool Function() isDisposed;

  int Function() _currentOpenGeneration;
  void Function() _abandonPendingOpen;
  bool Function() _hasSession;
  Duration Function() _evictionDelay;
  final Future<YouTubeAvailability> Function() _resolveYoutubeAvailability;

  /// Binds controller lifecycle delegates onto a shared slot owned by a
  /// keep-alive provider.
  void attachControllerDelegates({
    required bool Function() isDisposed,
    required int Function() currentOpenGeneration,
    required void Function() abandonPendingOpen,
    required bool Function() hasSession,
    required Duration Function() evictionDelay,
  }) {
    this.isDisposed = isDisposed;
    _currentOpenGeneration = currentOpenGeneration;
    _abandonPendingOpen = abandonPendingOpen;
    _hasSession = hasSession;
    _evictionDelay = evictionDelay;
  }

  /// Restores standalone defaults when the bound controller is disposed.
  void detachControllerDelegates() {
    isDisposed = () => false;
    _currentOpenGeneration = () => 0;
    _abandonPendingOpen = () {};
    _hasSession = () => false;
    _evictionDelay = () => kWarmedYoutubeSurfaceEvictionDelay;
  }

  /// Owned engine slot; raw writes bypass [bumpRev] for test seams, while
  /// production installs publish through [setOwned].
  PlayerEngine? owned;

  int? _openInFlightGen;
  Timer? _warmedYoutubeEviction;
  Future<void>? _pendingPriorSettle;

  /// Whether an open coordinated for the current generation is still active.
  bool get isOpenInFlight =>
      _openInFlightGen != null && _openInFlightGen == _currentOpenGeneration();

  /// Resolves the live engine in precedence order: test double, owned engine,
  /// or a newly allocated lazy default.
  PlayerEngine resolve() {
    final injected = testDouble();
    if (injected != null) return injected;
    final current = owned;
    if (current != null) return current;
    return _allocateDefault();
  }

  /// Resolves the live engine without allocating a lazy default (`build`-safe).
  PlayerEngine? resolveOrNull() => testDouble() ?? owned;

  /// Publishes [next] into [owned] and bumps the rev synchronously when the
  /// slot identity changes.
  void setOwned(PlayerEngine? next) {
    final previous = owned;
    owned = next;
    if (!identical(previous, next)) bumpRev();
  }

  PlayerEngine _allocateDefault() {
    final engine = allocateDefault();
    owned = engine;
    unawaited(
      Future<void>.microtask(() {
        if (isDisposed()) return;
        bumpRev();
      }),
    );
    return engine;
  }

  /// Latches [openGeneration] as actively coordinating the engine slot.
  void markOpenInFlight(int openGeneration) {
    _openInFlightGen = openGeneration;
  }

  /// Clears the open-in-flight latch if [openGeneration] still owns it.
  void clearOpenInFlightIfCurrent(int openGeneration) {
    if (_openInFlightGen == openGeneration) {
      _openInFlightGen = null;
    }
  }

  /// Unconditionally clears any open-in-flight latch (e.g. on session clear).
  void clearOpenInFlight() {
    _openInFlightGen = null;
  }

  /// Cancels any scheduled idle YouTube eviction timer.
  void cancelEviction() {
    _warmedYoutubeEviction?.cancel();
    _warmedYoutubeEviction = null;
  }

  /// Speculatively installs or re-arms a warmed YouTube engine when idle.
  void warmYoutubeSurface() {
    if (testDouble() != null) return;
    final resolved = resolvedYouTubeAvailability;
    if (resolved != null && !resolved.canPlay) return;
    if (isDisposed() || _hasSession() || isOpenInFlight) return;
    if (_pendingPriorSettle != null) return;
    if (defaultTargetPlatform != TargetPlatform.linux) {
      _installWarmedYoutubeEngine(const YouTubeAvailable());
      return;
    }
    unawaited(_warmYoutubeSurfaceAfterDecision());
  }

  Future<void> _warmYoutubeSurfaceAfterDecision() async {
    final availability = await _resolveYoutubeAvailability();
    if (!availability.canPlay) return;
    if (isDisposed() || _hasSession() || isOpenInFlight) return;
    if (_pendingPriorSettle != null) return;
    _installWarmedYoutubeEngine(availability);
  }

  void _installWarmedYoutubeEngine(YouTubeAvailability availability) {
    final current = owned;
    if (current != null && current is YoutubePlayerEngine) {
      current.warmVideoSurface();
      _scheduleWarmedYoutubeEviction(current);
      return;
    }
    if (current != null) return;
    final engine = YoutubePlayerEngine(availability: availability);
    setOwned(engine);
    engine.warmVideoSurface();
    _scheduleWarmedYoutubeEviction(engine);
  }

  void _scheduleWarmedYoutubeEviction(YoutubePlayerEngine engine) {
    final delay = _evictionDelay();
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
    if (isDisposed() || !identical(owned, engine)) return;
    if (_hasSession() || isOpenInFlight) return;

    setOwned(null);
    await _settlePriorSurface(
      engine,
      timeoutMessage:
          'warmed YouTube engine surface detach timed out after '
          '$kEngineSurfaceDetachTimeout; evicting anyway',
      errorMessage:
          'warmed YouTube engine surface detach failed; disposing anyway',
    );
    try {
      await engine.dispose();
      _log.info(
        'evicted warmed YouTube engine after $delay idle without an open',
      );
    } on Object catch (error, stackTrace) {
      _log.warning(
        'warmed YouTube engine dispose failed after eviction; '
        'identity slot stays empty',
        error,
        stackTrace,
      );
    }
  }

  Future<void> _settlePriorSurface(
    PlayerEngine previous, {
    required String timeoutMessage,
    String? errorMessage,
  }) async {
    final existing = _pendingPriorSettle;
    if (existing != null) {
      await existing;
    }
    final settle = _runSettlePriorSurface(
      previous,
      timeoutMessage: timeoutMessage,
      errorMessage: errorMessage,
    );
    _pendingPriorSettle = settle;
    try {
      await settle;
    } finally {
      if (identical(_pendingPriorSettle, settle)) {
        _pendingPriorSettle = null;
      }
    }
  }

  Future<void> _runSettlePriorSurface(
    PlayerEngine previous, {
    required String timeoutMessage,
    String? errorMessage,
  }) async {
    try {
      await previous.awaitSurfaceDetached().timeout(
        kEngineSurfaceDetachTimeout,
      );
    } on TimeoutException {
      _log.warning(timeoutMessage);
    } on Object catch (error, stackTrace) {
      if (errorMessage == null) rethrow;
      _log.warning(errorMessage, error, stackTrace);
    }
    await Future<void>.delayed(kEngineSurfaceSettleDelay);
  }

  /// Starts [previous]'s teardown without awaiting completion.
  void discardWithoutAwaiting(PlayerEngine previous) {
    unawaited(
      previous.dispose().catchError((Object error, StackTrace stackTrace) {
        _log.warning(
          'discarded engine dispose failed (${previous.runtimeType})',
          error,
          stackTrace,
        );
      }),
    );
  }

  Future<bool> _runSupersededSwapSteps({
    required OpenSteps steps,
    required PlayerEngine replacement,
    required PlayerEngine? priorOwned,
    required Future<void> Function() body,
  }) async {
    var superseded = false;
    try {
      await body();
      superseded = steps.isStale();
    } on OpenSupersededException {
      superseded = true;
    }
    if (!superseded) return true;
    try {
      await replacement.dispose();
    } on Object catch (error, stackTrace) {
      _log.warning(
        'superseded replacement dispose failed (${replacement.runtimeType})',
        error,
        stackTrace,
      );
    }
    if (identical(owned, replacement)) {
      setOwned(priorOwned);
    }
    return false;
  }

  /// Ensures [owned] matches [playable] (YouTube vs MediaKit), returning
  /// `true` when a new engine was installed and armed.
  Future<bool> ensureForPlayableSource({
    required PlayableSource playable,
    required int openGeneration,
    YouTubeAvailability? youtubeAvailability,
  }) async {
    if (testDouble() != null) return false;
    final steps = OpenSteps(
      isStale: () => _currentOpenGeneration() != openGeneration,
      logWarning: _log.warning,
    );
    if (steps.isStale()) return false;

    final wantYt = playable is YoutubePlayableSource;
    final prior = owned;
    final haveYt = prior is YoutubePlaybackEngine;

    var availability = youtubeAvailability;
    if (wantYt) {
      availability ??= await _resolveYoutubeAvailability();
      if (!availability.canPlay) return false;
    }

    if (prior != null && haveYt == wantYt) return false;
    if (steps.isStale()) return false;

    final next = wantYt
        ? YoutubePlayerEngine(availability: availability)
        : MediaKitPlayerEngine();
    setOwned(next);
    final landed = await _runSupersededSwapSteps(
      steps: steps,
      replacement: next,
      priorOwned: prior,
      body: () async {
        await steps.run(
          'yield to surface host',
          () => Future<void>.delayed(Duration.zero),
        );
        final pendingSettle = _pendingPriorSettle;
        if (pendingSettle != null) {
          await steps.run(
            'await pending prior surface settle',
            () => pendingSettle,
          );
        }
        if (prior == null) return;
        await steps.run(
          'await prior surface detach',
          () => _settlePriorSurface(
            prior,
            timeoutMessage:
                'prior engine surface detach timed out after '
                '$kEngineSurfaceDetachTimeout; continuing swap',
          ),
        );
        discardWithoutAwaiting(prior);
      },
    );
    if (!landed) return false;
    next.prepareNativeBackend();
    return true;
  }

  /// Replaces a wedged local/URL engine with a fresh [MediaKitPlayerEngine].
  Future<void> replaceWedgedLocalEngine() async {
    if (testDouble() != null) return;
    final old = owned;
    if (old == null || old is YoutubePlaybackEngine) return;
    final next = MediaKitPlayerEngine();
    next.prepareNativeBackend();
    setOwned(next);
    discardWithoutAwaiting(old);
  }

  /// Drives `engine.open` with the wedged-open retry ladder.
  Future<void> openEngineWithRetry({
    required PlayerEngine engine,
    required PlayableSource playable,
    required int openGeneration,
    required bool swappedAfterInstall,
    required Duration openTimeout,
    required Duration engineCommandTimeout,
  }) async {
    final firstTimeout = swappedAfterInstall
        ? engineCommandTimeout
        : openTimeout;
    try {
      await engine.open(playable).timeout(firstTimeout);
    } on TimeoutException {
      _log.warning(
        'engine.open timed out after $firstTimeout '
        '(${engine.runtimeType}); retrying once',
      );
      await replaceWedgedLocalEngine();
      if (_currentOpenGeneration() != openGeneration) return;
      final retryEngine = resolve();
      try {
        await retryEngine.open(playable).timeout(openTimeout);
      } on TimeoutException {
        _log.severe(
          'engine.open retry timed out after $openTimeout '
          '(${retryEngine.runtimeType}); invalidating open generation',
        );
        _abandonPendingOpen();
        rethrow;
      }
    }
  }
}
