/// Orchestrates [PlayerController.openMedia] resolve → engine → session publish.
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:enjoy_player/core/application/single_flight_gate.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/media/playable_source.dart';
import 'package:enjoy_player/core/platform/linux_platform_availability.dart';
import 'package:enjoy_player/core/utils/remote_thumbnail_url.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/data/subtitle/transcript_line.dart';
import 'package:enjoy_player/features/library/domain/media.dart';
import 'package:enjoy_player/features/player/application/echo_mode_provider.dart';
import 'package:enjoy_player/features/player/application/playback_open_resolver.dart';
import 'package:enjoy_player/features/player/application/playback_session_persister.dart';
import 'package:enjoy_player/features/player/application/player_engine_capabilities.dart';
import 'package:enjoy_player/features/player/application/player_engine_constants.dart';
import 'package:enjoy_player/features/player/application/player_engine_slot.dart';
import 'package:enjoy_player/features/player/application/player_open_side_effects.dart';
import 'package:enjoy_player/features/player/application/player_position_tracker.dart';
import 'package:enjoy_player/features/player/application/player_preferences_provider.dart';
import 'package:enjoy_player/features/player/application/video_poster_capture_service.dart';
import 'package:enjoy_player/features/player/domain/media_relocate_exception.dart';
import 'package:enjoy_player/features/player/domain/open_media_options.dart';
import 'package:enjoy_player/features/player/domain/playback_session.dart';
import 'package:enjoy_player/features/player/domain/youtube_playback_unavailable_exception.dart';
import 'package:enjoy_player/features/transcript/application/transcript_blur_mode_provider.dart';
import 'package:enjoy_player/features/transcript/application/transcript_repository_provider.dart';
import 'package:enjoy_player/data/subtitle/transcript_cue_lookup.dart';

final _openLog = logNamed('PlayerOpenCoordinator');

/// Control-flow exception thrown by [OpenSteps] when the guarded open
/// generation is superseded.
class OpenSupersededException implements Exception {
  const OpenSupersededException(this.step);

  final String step;

  @override
  String toString() => 'OpenSupersededException($step)';
}

/// Generation-guarded step runner for the open and swap choreography.
class OpenSteps {
  OpenSteps({required this.isStale, this.logWarning});

  final bool Function() isStale;
  final void Function(String message)? logWarning;

  /// Runs [step] and throws [OpenSupersededException] if [isStale] flips
  /// before or during the await (after running optional [onSuperseded]).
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

  /// [run] bounded by [limit]; logs and swallows [TimeoutException] so a wedged
  /// post-open command cannot hold the open indefinitely.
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
        (logWarning ?? _openLog.warning)(
          '$what timed out after $limit (engine event pump wedged?); '
          'continuing without it',
        );
      }
    }, onSuperseded: onSuperseded);
  }
}

/// Coordinates media open resolution, engine swap, open retry, state restore,
/// and session publication for [PlayerController].
class PlayerOpenCoordinator {
  PlayerOpenCoordinator({
    required this.ref,
    required this.engineSlot,
    required this.positionTracker,
    required this.openGate,
    required this.getSession,
    required this.setSession,
    Future<YouTubeAvailability> Function()? resolveYoutubeAvailability,
  }) : _resolveYoutubeAvailability =
           resolveYoutubeAvailability ?? resolveYouTubeAvailability;

  final Ref ref;
  final PlayerEngineSlot engineSlot;
  final PlayerPositionTracker positionTracker;
  final SingleFlightGate openGate;
  final PlaybackSession? Function() getSession;
  final void Function(PlaybackSession? next) setSession;
  final Future<YouTubeAvailability> Function() _resolveYoutubeAvailability;

  /// Runs the unguarded open sequence for [mediaId], unwinding quietly when
  /// superseded by a newer generation.
  Future<void> run(
    String mediaId, {
    OpenMediaOptions options = OpenMediaOptions.defaults,
    Duration openTimeout = kEngineOpenTimeout,
    Duration engineCommandTimeout = kEngineCommandTimeout,
  }) async {
    final gen = openGate.generation;
    final steps = OpenSteps(isStale: () => openGate.isStale(gen));

    try {
      await steps.run('flush previous playback session', () async {
        final persister = ref.read(playbackSessionPersisterProvider);
        final previous = getSession();
        if (previous == null) {
          persister.cancel();
          return;
        }
        try {
          await persister.flush(
            mediaId: previous.mediaId,
            dexieTargetType: previous.dexieTargetType,
            session: previous,
          );
        } catch (e, st) {
          _openLog.warning('flushing previous playback session failed', e, st);
        }
      });

      final resolved = await steps.run('resolve playback open', () async {
        final open = await resolvePlaybackOpen(
          ref.read(appDatabaseProvider),
          mediaId,
        );
        if (open == null) {
          throw StateError('No playable source for media $mediaId');
        }
        return open;
      });

      final video = resolved.video;
      final kind = resolved.kind;
      final dexie = resolved.dexieTargetType;
      final title = resolved.title;
      final playable = resolved.playable;
      final thumb = resolved.thumbnailUrl;
      final language = resolved.language;
      final durationSec = resolved.durationSeconds;

      YouTubeAvailability? youtubeAvailability;
      if (playable is YoutubePlayableSource) {
        youtubeAvailability = await steps.run(
          'gate YouTube availability (ADR-0091)',
          () async {
            final availability = await _resolveYoutubeAvailability();
            if (availability.canPlay) return availability;
            throw YouTubePlaybackUnavailableException.fromAvailability(
              availability as YouTubeUnavailable,
              videoId: playable.videoId,
            );
          },
        );
      }

      schedulePlayerOpenSideEffects(
        ref,
        isStale: () => openGate.isStale(gen),
        mediaId: mediaId,
        dexieTargetType: dexie,
      );

      await steps.run(
        'cancel position tracker',
        () => positionTracker.cancel(),
      );

      final swapped = await steps.run(
        'ensure engine for playable source',
        () => engineSlot.ensureForPlayableSource(
          playable: playable,
          openGeneration: gen,
          youtubeAvailability: youtubeAvailability,
        ),
      );

      final engine = engineSlot.resolve();

      String? openPosterUrl;
      if (playable is YoutubePlayableSource) {
        openPosterUrl = remoteThumbnailForCard(
          thumb,
          youtubeVideoId: playable.videoId,
          mediaUrl: video?.mediaUrl,
        );
      }
      final metadata = engine.metadata;
      if (metadata != null) {
        metadata.markOpenTimingStart();
        metadata.setPosterUrl(openPosterUrl);
      }
      engine.warmVideoSurface();

      final persistedFuture =
          ref
              .read(appDatabaseProvider)
              .echoSessionDao
              .getLatestForTarget(dexie, mediaId)
            ..ignore();

      await steps.run(
        'open engine with retry',
        () => engineSlot.openEngineWithRetry(
          engine: engine,
          playable: playable,
          openGeneration: gen,
          swappedAfterInstall: swapped,
          openTimeout: openTimeout,
          engineCommandTimeout: engineCommandTimeout,
        ),
        onSuperseded: () async {
          try {
            await engine.stop();
          } on Object catch (e, st) {
            _openLog.warning('engine stop on superseded open failed', e, st);
          }
        },
      );

      final SubtitleTrackControl? subtitles = switch (engine) {
        SubtitleTrackControl control => control,
        _ => null,
      };
      if (subtitles != null) {
        await steps.runBounded(
          'disableRenderedSubtitles',
          subtitles.disableRenderedSubtitles,
          limit: engineCommandTimeout,
        );
      }

      await steps.runBounded(
        'applyCurrentToEngine',
        () => ref
            .read(playerPreferencesCtrlProvider.notifier)
            .applyCurrentToEngine(),
        limit: engineCommandTimeout,
      );

      final persisted = await steps.run(
        'read persisted echo session',
        () => persistedFuture,
      );

      final posMs = options.restorePosition
          ? (persisted?.currentTimeMs ?? 0)
          : 0;
      if (posMs > 0) {
        await steps.runBounded(
          'position restore seek',
          () => engine.seek(Duration(milliseconds: posMs)),
          limit: engineCommandTimeout,
        );
      }

      final echoMode = ref.read(echoModeProvider.notifier);
      if (options.restoreEcho && persisted != null && persisted.echoActive) {
        echoMode.restoreFromSession(
          startLine: persisted.echoStartLine,
          endLine: persisted.echoEndLine,
          echoStartMs: persisted.echoStartMs ?? 0,
          echoEndMs: persisted.echoEndMs ?? 0,
        );
      } else {
        echoMode.deactivate();
      }
      final echoRestored =
          options.restoreEcho && persisted != null && persisted.echoActive;
      final blurToRestore = options.restoreEcho && !echoRestored
          ? (persisted?.blurActive ?? false)
          : false;
      ref
          .read(transcriptBlurModeProvider.notifier)
          .restoreFromSession(blurToRestore);
      if (blurToRestore && options.restoreEcho) {
        final validPersistedEcho =
            persisted != null &&
            persisted.echoStartLine >= 0 &&
            persisted.echoEndLine >= persisted.echoStartLine &&
            (persisted.echoEndMs ?? 0) > (persisted.echoStartMs ?? 0);
        if (validPersistedEcho) {
          echoMode.restoreFromSession(
            startLine: persisted.echoStartLine,
            endLine: persisted.echoEndLine,
            echoStartMs: persisted.echoStartMs ?? 0,
            echoEndMs: persisted.echoEndMs ?? 0,
          );
        } else {
          final transcriptRepo = ref.read(transcriptRepositoryProvider);
          final rows = await transcriptRepo.transcriptRowsForMedia(mediaId);
          final lines = rows.isNotEmpty
              ? await transcriptRepo.linesForRowPreloaded(rows.first)
              : const <TranscriptLine>[];
          if (openGate.isStale(gen)) {
            throw const OpenSupersededException('decode blur echo timeline');
          }
          if (lines.isNotEmpty) {
            final posSec = posMs / 1000.0;
            final idx = indexOfActiveLine(lines, posSec);
            final safeIdx = idx >= 0 ? idx : 0;
            final line = lines[safeIdx];
            echoMode.restoreFromSession(
              startLine: safeIdx,
              endLine: safeIdx,
              echoStartMs: line.startMs,
              echoEndMs: line.startMs + line.durationMs,
            );
          }
        }
      }

      final now = DateTime.now();
      setSession(
        PlaybackSession(
          mediaId: mediaId,
          dexieTargetType: dexie,
          mediaType: kind.storageValue,
          mediaTitle: title,
          thumbnailUrl: thumb,
          durationSeconds: durationSec > 0
              ? durationSec.toDouble()
              : posMs / 1000.0,
          currentTimeSeconds: posMs / 1000.0,
          currentSegmentIndex: options.restorePosition
              ? (persisted?.currentSegmentIndex ?? -1)
              : -1,
          language: language,
          startedAt: now,
          lastActiveAt: now,
        ),
      );

      positionTracker.subscribe(
        openGeneration: gen,
        mediaId: mediaId,
        dexieTargetType: dexie,
      );

      if (playable is YoutubePlayableSource) {
        scheduleYoutubeMetadataRefresh(
          ref,
          mediaId: mediaId,
          openGeneration: gen,
          engine: engine,
          currentOpenGeneration: () => openGate.generation,
          currentSessionMediaId: () => getSession()?.mediaId,
        );
      }

      if (kind == MediaKind.video && video != null && engine is PosterCapture) {
        ref
            .read(videoPosterCaptureServiceProvider)
            .scheduleCapture(
              mediaId: mediaId,
              video: video,
              restoredPositionMs: posMs,
              gen: gen,
              currentOpenGeneration: () => openGate.generation,
              currentSessionMediaId: () => getSession()?.mediaId,
              sessionDurationSeconds: () => getSession()?.durationSeconds,
              activeEngine: engine,
              onSessionThumbnail: (path) {
                final live = getSession();
                if (live == null || live.mediaId != mediaId) {
                  _openLog.fine(
                    'dropping late poster thumbnail for $mediaId: live session is '
                    '${live?.mediaId ?? 'null'}',
                  );
                  return;
                }
                setSession(live.copyWith(thumbnailUrl: path));
              },
            );
      }
    } on OpenSupersededException {
      return;
    }
  }

  /// Runs [run] and invokes [onFailureResetSession] before logging and
  /// rethrowing non-superseded failures.
  Future<void> runGuarded(
    String mediaId, {
    required void Function() onFailureResetSession,
    OpenMediaOptions options = OpenMediaOptions.defaults,
  }) async {
    try {
      await run(mediaId, options: options);
    } on MediaNeedsRelocateException catch (e, st) {
      onFailureResetSession();
      _openLog.info('openMedia needs relocate for $mediaId', e, st);
      rethrow;
    } on Object catch (e, st) {
      onFailureResetSession();
      _openLog.severe('openMedia failed for $mediaId', e, st);
      rethrow;
    }
  }
}
