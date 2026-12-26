/// Orchestrates `PlayerController.openMedia` resolve → engine → session publish.
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:enjoy_player/core/application/single_flight_gate.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/media/playable_source.dart';
import 'package:enjoy_player/core/platform/linux_platform_availability.dart';
import 'package:enjoy_player/core/utils/remote_thumbnail_url.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/features/library/domain/media.dart';
import 'package:enjoy_player/features/player/application/open_steps.dart';
import 'package:enjoy_player/features/player/application/playback_open_resolver.dart';
import 'package:enjoy_player/features/player/application/playback_session_persister.dart';
import 'package:enjoy_player/features/player/application/player_engine.dart';
import 'package:enjoy_player/features/player/application/player_engine_capabilities.dart';
import 'package:enjoy_player/features/player/application/player_engine_constants.dart';
import 'package:enjoy_player/features/player/application/player_engine_slot.dart';
import 'package:enjoy_player/features/player/application/player_open_side_effects.dart';
import 'package:enjoy_player/features/player/application/player_open_state_restore.dart';
import 'package:enjoy_player/features/player/application/player_position_tracker.dart';
import 'package:enjoy_player/features/player/application/player_preferences_provider.dart';
import 'package:enjoy_player/features/player/application/video_poster_capture_service.dart';
import 'package:enjoy_player/features/player/domain/media_relocate_exception.dart';
import 'package:enjoy_player/features/player/domain/open_media_options.dart';
import 'package:enjoy_player/features/player/domain/playback_session.dart';
import 'package:enjoy_player/features/player/domain/youtube_playback_unavailable_exception.dart';

export 'package:enjoy_player/features/player/application/open_steps.dart';

final _openLog = logNamed('PlayerOpenCoordinator');

/// Coordinates media open resolution, engine swap, open retry, state restore,
/// and session publication for `PlayerController`.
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
      await _flushPreviousSession(steps);
      final (:resolved, :youtubeAvailability) = await _resolveAndGateYoutube(
        steps,
        mediaId,
      );
      final (:engine, :persistedFuture) = await _prepareAndOpenEngine(
        steps,
        mediaId: mediaId,
        gen: gen,
        resolved: resolved,
        youtubeAvailability: youtubeAvailability,
        openTimeout: openTimeout,
        engineCommandTimeout: engineCommandTimeout,
      );
      final (:persisted, :posMs) = await _restorePersistedState(
        steps,
        mediaId: mediaId,
        gen: gen,
        engine: engine,
        persistedFuture: persistedFuture,
        options: options,
        engineCommandTimeout: engineCommandTimeout,
      );
      _publishSessionAndPostOpenTasks(
        mediaId: mediaId,
        gen: gen,
        resolved: resolved,
        engine: engine,
        persisted: persisted,
        posMs: posMs,
        options: options,
      );
    } on OpenSupersededException {
      return;
    }
  }

  Future<void> _flushPreviousSession(OpenSteps steps) {
    return steps.run('flush previous playback session', () async {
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
  }

  Future<
    ({PlaybackOpenResolved resolved, YouTubeAvailability? youtubeAvailability})
  >
  _resolveAndGateYoutube(OpenSteps steps, String mediaId) async {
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

    final playable = resolved.playable;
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

    return (resolved: resolved, youtubeAvailability: youtubeAvailability);
  }

  Future<({PlayerEngine engine, Future<EchoSessionRow?> persistedFuture})>
  _prepareAndOpenEngine(
    OpenSteps steps, {
    required String mediaId,
    required int gen,
    required PlaybackOpenResolved resolved,
    required YouTubeAvailability? youtubeAvailability,
    required Duration openTimeout,
    required Duration engineCommandTimeout,
  }) async {
    final dexie = resolved.dexieTargetType;
    final playable = resolved.playable;

    schedulePlayerOpenSideEffects(
      ref,
      isStale: () => openGate.isStale(gen),
      mediaId: mediaId,
      dexieTargetType: dexie,
    );

    await steps.run('cancel position tracker', () => positionTracker.cancel());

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
        resolved.thumbnailUrl,
        youtubeVideoId: playable.videoId,
        mediaUrl: resolved.video?.mediaUrl,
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

    return (engine: engine, persistedFuture: persistedFuture);
  }

  Future<({EchoSessionRow? persisted, int posMs})> _restorePersistedState(
    OpenSteps steps, {
    required String mediaId,
    required int gen,
    required PlayerEngine engine,
    required Future<EchoSessionRow?> persistedFuture,
    required OpenMediaOptions options,
    required Duration engineCommandTimeout,
  }) async {
    final persisted = await steps.run(
      'read persisted echo session',
      () => persistedFuture,
    );

    final posMs = options.restorePosition ? (persisted?.currentTimeMs ?? 0) : 0;
    if (posMs > 0) {
      await steps.runBounded(
        'position restore seek',
        () => engine.seek(Duration(milliseconds: posMs)),
        limit: engineCommandTimeout,
      );
    }

    await restoreEchoAndBlurState(
      ref,
      mediaId: mediaId,
      persisted: persisted,
      posMs: posMs,
      restoreEcho: options.restoreEcho,
      isStale: () => openGate.isStale(gen),
    );

    return (persisted: persisted, posMs: posMs);
  }

  void _publishSessionAndPostOpenTasks({
    required String mediaId,
    required int gen,
    required PlaybackOpenResolved resolved,
    required PlayerEngine engine,
    required EchoSessionRow? persisted,
    required int posMs,
    required OpenMediaOptions options,
  }) {
    final video = resolved.video;
    final kind = resolved.kind;
    final dexie = resolved.dexieTargetType;
    final playable = resolved.playable;
    final durationSec = resolved.durationSeconds;

    final now = DateTime.now();
    setSession(
      PlaybackSession(
        mediaId: mediaId,
        dexieTargetType: dexie,
        mediaType: kind.storageValue,
        mediaTitle: resolved.title,
        thumbnailUrl: resolved.thumbnailUrl,
        durationSeconds: durationSec > 0
            ? durationSec.toDouble()
            : posMs / 1000.0,
        currentTimeSeconds: posMs / 1000.0,
        currentSegmentIndex: options.restorePosition
            ? (persisted?.currentSegmentIndex ?? -1)
            : -1,
        language: resolved.language,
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
