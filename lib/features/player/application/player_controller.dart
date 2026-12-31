/// Owns [PlaybackSession] state and orchestrates [PlayerEngine] + side services.
library;

import 'dart:async';

import 'package:enjoy_player/core/application/app_language_catalog.dart';
import 'package:enjoy_player/core/application/single_flight_gate.dart';
import 'package:enjoy_player/core/platform/webview_software_gl_marker.dart';
import 'package:enjoy_player/core/player/player_metadata_patcher.dart';
import 'package:enjoy_player/features/library/application/library_repository_provider.dart';
import 'package:enjoy_player/features/player/application/completion_loop.dart';
import 'package:enjoy_player/features/player/application/echo_mode_provider.dart';
import 'package:enjoy_player/features/player/application/playback_session_persister.dart';
import 'package:enjoy_player/features/player/application/player_engine.dart';
import 'package:enjoy_player/features/player/application/player_engine_constants.dart';
import 'package:enjoy_player/features/player/application/player_engine_slot.dart';
import 'package:enjoy_player/features/player/application/player_engine_slot_provider.dart';
import 'package:enjoy_player/features/player/application/player_open_coordinator.dart';
import 'package:enjoy_player/features/player/application/player_position_tracker.dart';
import 'package:enjoy_player/features/player/application/player_preferences_provider.dart';
import 'package:enjoy_player/features/player/domain/echo_window.dart';
import 'package:enjoy_player/features/player/domain/open_media_options.dart';
import 'package:enjoy_player/features/player/domain/playback_session.dart';
import 'package:enjoy_player/features/player/domain/transport_decisions.dart';
import 'package:enjoy_player/features/transcript/application/transcript_blur_mode_provider.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'player_controller.g.dart';

/// Deterministic end-of-media completion loop (ADR-0044).
///
/// Mirrors the generation-counter + single-flight pattern from
/// [SingleFlightGate]: the transport drives itself off `await`ed completion
/// futures instead of polling the position stream, and every in-flight await
/// captures a generation id so a stale completion from a previous media (or a
/// duplicate `completed` event from mpv) is a no-op.
@Riverpod(keepAlive: true)
class PlayerController extends _$PlayerController {
  /// Thin view onto [engineSlot]'s owned engine; raw writes bypass the rev
  /// bump for test seams while production installs use [PlayerEngineSlot.setOwned].
  PlayerEngine? ownedEngine() => engineSlot.owned;
  void setOwnedEngine(PlayerEngine? next) => engineSlot.owned = next;

  /// Backwards-compatible alias for [engineSlot] consumed by surface hosts.
  PlayerEngineSlot engineIdentity() => engineSlot;

  late final PlayerEngineSlot engineSlot = ref.read(playerEngineSlotProvider);

  late final PlayerPositionTracker _positionTracker = PlayerPositionTracker(
    ref: ref,
    getEngine: activeEngine,
    getSession: () => state,
    setSession: (next) => state = next,
    currentOpenGeneration: () => _openGate.generation,
  );

  final SingleFlightGate _openGate = SingleFlightGate();

  late final PlayerOpenCoordinator openCoordinator = PlayerOpenCoordinator(
    ref: ref,
    engineSlot: engineSlot,
    positionTracker: _positionTracker,
    openGate: _openGate,
    getSession: () => state,
    setSession: (next) => state = next,
  );

  late final CompletionLoop _completionLoop = CompletionLoop(
    engine: activeEngine,
    activeMediaId: () => state?.mediaId,
    isDisposed: () => _disposed,
    repeatMode: () => ref.read(playerPreferencesCtrlProvider).repeatMode,
    echoSnapshot: () {
      final echo = ref.read(echoModeProvider);
      return (active: echo.active, startTimeSeconds: echo.startTimeSeconds);
    },
  );

  final SoftwareGlStallVerdictLatch _softwareGlStallLatch =
      SoftwareGlStallVerdictLatch();

  bool _disposed = false;

  /// Test seam for the warmed YouTube idle eviction window.
  @visibleForTesting
  static Duration warmedYoutubeEvictionDelay =
      kWarmedYoutubeSurfaceEvictionDelay;

  Future<void> _teardown = Future<void>.value();

  Future<void> teardown() => _teardown;

  int openGeneration() => _openGate.generation;

  bool isOpenStale(int gen) => _openGate.isStale(gen);

  PlaybackSession? session() => state;

  void publishSession(PlaybackSession? next) => state = next;

  /// Resolves the live engine through [engineSlot].
  PlayerEngine activeEngine() => engineSlot.resolve();

  PlayerEngine engine() => activeEngine();

  @override
  PlaybackSession? build() {
    engineSlot.attachControllerDelegates(
      isDisposed: () => _disposed,
      currentOpenGeneration: () => _openGate.generation,
      abandonPendingOpen: abandonPendingOpen,
      hasSession: () => state != null,
      evictionDelay: () => warmedYoutubeEvictionDelay,
    );
    final patcher = ref.read(playerMetadataPatcherProvider);
    void onPatchIfCurrent({
      required String mediaId,
      int? openGeneration,
      String? title,
      String? thumbnailUrl,
      String? language,
    }) {
      if (openGeneration != null && this.openGeneration() != openGeneration) {
        return;
      }
      final current = state;
      if (current?.mediaId != mediaId) return;
      applySessionPatch(
        thumbnailUrl == null
            ? current!.copyWith(mediaTitle: title, language: language)
            : current!.copyWith(
                mediaTitle: title,
                thumbnailUrl: thumbnailUrl,
                language: language,
              ),
      );
    }

    void onPatchLanguageIfUnknown({
      required String mediaId,
      required String language,
    }) {
      final current = state;
      if (current == null ||
          current.mediaId != mediaId ||
          !isUnknownMediaLanguageTag(current.language)) {
        return;
      }
      onPatchIfCurrent(mediaId: mediaId, language: language);
    }

    patcher.register(
      patchLanguageIfUnknown: onPatchLanguageIfUnknown,
      patchIfCurrent: onPatchIfCurrent,
    );
    final persister = ref.read(playbackSessionPersisterProvider);
    ref.onDispose(() {
      patcher.clear(
        patchLanguageIfUnknown: onPatchLanguageIfUnknown,
        patchIfCurrent: onPatchIfCurrent,
      );
      _teardown = _disposeResources(persister);
    });

    return null;
  }

  Future<void> _disposeResources(PlaybackSessionPersister persister) async {
    if (_disposed) return;
    _disposed = true;
    engineSlot.cancelEviction();
    engineSlot.detachControllerDelegates();
    _completionLoop.bump();
    persister.cancel();
    await _positionTracker.cancel();
    final engine = ownedEngine();
    setOwnedEngine(null);
    await engine?.dispose();
  }

  Future<void> openMedia(
    String mediaId, {
    OpenMediaOptions options = OpenMediaOptions.defaults,
  }) async {
    if (state?.mediaId == mediaId) {
      if (!options.restoreEcho) {
        ref.read(echoModeProvider.notifier).deactivate();
      }
      unawaited(
        ref.read(mediaLibraryRepositoryProvider).touchMediaUpdatedAt(mediaId),
      );
      return;
    }

    final gen = _openGate.bump();
    engineSlot.markOpenInFlight(gen);
    engineSlot.cancelEviction();
    _completionLoop.bump();

    try {
      await openCoordinator.runGuarded(
        mediaId,
        options: options,
        onFailureResetSession: () {
          if (!_openGate.isStale(gen)) {
            state = null;
          }
        },
      );
    } finally {
      engineSlot.clearOpenInFlightIfCurrent(gen);
    }

    if (!_disposed && !_openGate.isStale(gen) && state?.mediaId == mediaId) {
      _completionLoop.arm();
      unawaited(
        ref.read(mediaLibraryRepositoryProvider).touchMediaUpdatedAt(mediaId),
      );
    }
  }

  Future<void> seekTo(
    Duration target, {
    EchoWindow? echoWindowForSeekClamp,
  }) async {
    _completionLoop.bump();
    final echo = ref.read(echoModeProvider);
    final seconds = secondsFromDuration(target);
    if (decideSeekRouting(echoActive: echo.active)) {
      final clamped = await _positionTracker.echoEnforcer.clampAndSeek(
        seconds,
        override: echoWindowForSeekClamp,
      );
      _positionTracker.highlightGapSkipper.onManualSeek(
        clamped,
        syncGroup: false,
      );
    } else {
      _positionTracker.highlightGapSkipper.onManualSeek(seconds);
      await activeEngine().seek(durationFromSeconds(seconds));
    }
    _completionLoop.arm();
  }

  Future<void> seekToSeconds(
    double seconds, {
    EchoWindow? echoWindowForSeekClamp,
  }) async {
    await seekTo(
      durationFromSeconds(seconds),
      echoWindowForSeekClamp: echoWindowForSeekClamp,
    );
  }

  Future<void> togglePlay() async {
    await activeEngine().playOrPause();
    _completionLoop.arm();
  }

  Future<void> play() async {
    await activeEngine().play();
    _completionLoop.arm();
  }

  Future<void> clear({bool keepVideoSurface = false}) async {
    _completionLoop.bump();
    await _positionTracker.cancel();

    final current = state;
    final persister = ref.read(playbackSessionPersisterProvider);
    if (current != null) {
      await persister.flush(
        mediaId: current.mediaId,
        dexieTargetType: current.dexieTargetType,
        session: current,
      );
    } else {
      persister.cancel();
    }

    _openGate.bump();
    engineSlot.clearOpenInFlight();

    final engine = activeEngine();

    ref.read(echoModeProvider.notifier).deactivate();
    ref.read(transcriptBlurModeProvider.notifier).deactivate();
    state = null;

    await engine.teardownAfterClear(keepSurfaceMounted: keepVideoSurface);
  }

  void warmYoutubeSurface() => engineSlot.warmYoutubeSurface();

  /// Records the Linux webview hardware frame-export stall verdict once per
  /// controller and arms software GL for the next launch ([ADR-0098]).
  Future<bool> markSoftwareGlStallVerdict() =>
      _softwareGlStallLatch.recordOnce(isDisposed: () => _disposed);

  void abandonPendingOpen() {
    _openGate.bump();
    _completionLoop.bump();
  }

  /// Called by [PlayerMetadataService] after lazy title/thumbnail refresh.
  void applySessionPatch(PlaybackSession patched) {
    if (state?.mediaId != patched.mediaId) return;
    state = patched;
  }
}
