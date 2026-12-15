/// Open-scope contracts and guarded step runner for [runPlayerOpen].
library;

import 'dart:async';

import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/features/player/application/echo_mode_provider.dart';
import 'package:enjoy_player/features/player/application/playback_session_persister.dart';
import 'package:enjoy_player/features/player/application/player_engine.dart';
import 'package:enjoy_player/features/player/application/player_engine_constants.dart';
import 'package:enjoy_player/features/player/application/player_position_tracker.dart';
import 'package:enjoy_player/features/player/application/player_preferences_provider.dart';
import 'package:enjoy_player/features/player/application/video_poster_capture_service.dart';
import 'package:enjoy_player/features/player/domain/playable_source.dart';
import 'package:enjoy_player/features/player/domain/playback_session.dart';
import 'package:enjoy_player/features/transcript/application/transcript_blur_mode_provider.dart';

final _scopeLog = logNamed('PlayerOpenCoordinator');

/// Thrown by [OpenSteps.run] / [OpenSteps.runBounded] when the open
/// generation they guard has moved on: pure control flow for unwinding a
/// superseded open.
class OpenSupersededException implements Exception {
  const OpenSupersededException(this.step);

  /// The guarded step that observed the stale generation.
  final String step;

  @override
  String toString() => 'OpenSupersededException($step)';
}

/// Generation-guarded step runner for the open choreography (issue #750).
class OpenSteps {
  OpenSteps({required this.isStale, this.logWarning});

  /// Whether the guarded open generation has moved on (a newer open / clear /
  /// abandon). Sync sections query this instead of hand-rolling the check.
  final bool Function() isStale;

  /// Where [runBounded] reports a swallowed wedge timeout; defaults to the
  /// open coordinator's log.
  final void Function(String message)? logWarning;

  /// Runs [step] as one guarded unit and returns its result. Skips the step
  /// when the generation already moved on; when it moves on while [step]
  /// awaits, runs [onSuperseded] and throws [OpenSupersededException].
  Future<T> run<T>(
    String what,
    Future<T> Function() step, {
    Future<void> Function()? onSuperseded,
  }) async {
    if (isStale()) throw OpenSupersededException(what);
    final result = await step();
    if (isStale()) {
      if (onSuperseded != null) await onSuperseded();
      throw OpenSupersededException(what);
    }
    return result;
  }

  /// [run] bounded by [limit]: a wedged engine command is logged and
  /// swallowed so it cannot hold the open hostage.
  Future<void> runBounded(
    String what,
    Future<void> Function() step, {
    Duration limit = kEngineCommandTimeout,
    Future<void> Function()? onSuperseded,
  }) {
    return run<void>(what, () async {
      try {
        await step().timeout(limit);
      } on TimeoutException {
        (logWarning ?? _scopeLog.warning)(
          '$what timed out after $limit (engine event pump wedged?); '
          'continuing without it',
        );
      }
    }, onSuperseded: onSuperseded);
  }
}

/// Single resolver-based dependency channel for [runPlayerOpen] (issue #750).
final class PlayerOpenDeps {
  PlayerOpenDeps({
    required this.persister,
    required this.db,
    required this.preferences,
    required this.echoMode,
    required this.blurMode,
    required this.posterService,
    required this.scheduleOpenSideEffects,
    required this.scheduleYoutubeMetadata,
  });

  /// Previous-session flush / cancel before the new media's restore (#653).
  final PlaybackSessionPersister Function() persister;

  /// Library rows + echo-session reads for the open.
  final AppDatabase Function() db;

  /// Applies persisted volume/rate to the freshly opened engine.
  final PlayerPreferencesCtrl Function() preferences;

  /// Echo / transcript-blur restore for the media being opened.
  final EchoMode Function() echoMode;
  final TranscriptBlurMode Function() blurMode;

  /// Frame capture for stored video thumbnails (capability-gated by caller).
  final VideoPosterCaptureService Function() posterService;

  /// Fire-and-forget transcript resolve + recording pull, bound to the
  /// controller's `Ref` and the per-open staleness check.
  final void Function({
    required int openGeneration,
    required String mediaId,
    required String dexieTargetType,
  })
  scheduleOpenSideEffects;

  /// Lazy oEmbed refresh after a YouTube open, with freshness callbacks
  /// bound to the controller's live generation/session.
  final void Function({
    required int openGeneration,
    required String mediaId,
    required PlayerEngine engine,
  })
  scheduleYoutubeMetadata;
}

/// Open-scope seam [runPlayerOpen] receives from the player controller.
abstract interface class PlayerOpenScope {
  /// The open generation captured at entry; feeds every guard and freshness
  /// callback.
  int get openGeneration;

  /// Whether [gen] has been superseded by a newer open / clear / abandon.
  bool isOpenStale(int gen);

  PlayerEngine get activeEngine;

  /// The current session: the previous media's at flush time, the newly
  /// published one afterwards.
  PlaybackSession? get session;

  /// The sole session-publication point for the open choreography.
  void publishSession(PlaybackSession? next);

  PlayerPositionTracker get positionTracker;

  /// Ensures the owned engine matches [playable].
  Future<bool> ensureEngineForPlayableSource({
    required PlayableSource playable,
    required int openGeneration,
  });

  /// Drives `engine.open` with the wedged-open retry ladder.
  Future<void> openEngineWithRetry({
    required PlayerEngine engine,
    required PlayableSource playable,
    required int openGeneration,
    required bool swappedAfterInstall,
    required Duration openTimeout,
    required Duration engineCommandTimeout,
  });

  /// Single dependency channel replacing raw `Ref.read` in the choreography.
  PlayerOpenDeps get deps;
}
