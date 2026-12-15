/// Orchestrates [PlayerController.openMedia] resolve → engine → session publish.
///
/// The choreography runs over ONE seam (issue #750): a [PlayerOpenScope]
/// carrying open state, the two engine-swap operations it uses, and a single
/// [PlayerOpenDeps] dependency channel — never a raw `Ref`. Every async step
/// goes through [OpenSteps] so stale-generation handling cannot be omitted.
library;

import 'dart:async';

import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/platform/linux_platform_availability.dart';
import 'package:enjoy_player/core/utils/remote_thumbnail_url.dart';
import 'package:enjoy_player/data/subtitle/transcript_line.dart';
import 'package:enjoy_player/features/library/domain/media.dart';
import 'package:enjoy_player/features/player/application/player_engine_capabilities.dart';
import 'package:enjoy_player/features/player/application/player_engine_constants.dart';
import 'package:enjoy_player/features/player/application/playback_open_resolver.dart';
import 'package:enjoy_player/features/player/application/player_open_scope.dart';
import 'package:enjoy_player/features/player/domain/media_relocate_exception.dart';
import 'package:enjoy_player/features/player/domain/open_media_options.dart';
import 'package:enjoy_player/features/player/domain/playable_source.dart';
import 'package:enjoy_player/features/player/domain/playback_session.dart';
import 'package:enjoy_player/features/player/domain/youtube_playback_unavailable_exception.dart';
import 'package:enjoy_player/features/transcript/data/transcript_timeline_codec.dart';

export 'player_open_scope.dart';

final _openLog = logNamed('PlayerOpenCoordinator');

Future<void> runPlayerOpen(
  PlayerOpenScope scope,
  String mediaId, {
  OpenMediaOptions options = OpenMediaOptions.defaults,
  Duration openTimeout = kEngineOpenTimeout,
  Duration engineCommandTimeout = kEngineCommandTimeout,
}) async {
  final gen = scope.openGeneration;
  final deps = scope.deps;
  final steps = OpenSteps(isStale: () => scope.isOpenStale(gen));

  try {
    await steps.run('flush previous playback session', () async {
      final previous = scope.session;
      if (previous == null) {
        deps.persister().cancel();
        return;
      }
      try {
        await deps.persister().flush(
          mediaId: previous.mediaId,
          dexieTargetType: previous.dexieTargetType,
          session: previous,
        );
      } catch (e, st) {
        _openLog.warning('flushing previous playback session failed', e, st);
      }
    });

    final resolved = await steps.run('resolve playback open', () async {
      final open = await resolvePlaybackOpen(deps.db(), mediaId);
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

    await steps.run('gate YouTube availability (ADR-0091)', () async {
      if (playable is! YoutubePlayableSource) return;
      final availability = await resolveYouTubeAvailability();
      if (availability.canPlay) return;
      throw YouTubePlaybackUnavailableException.fromAvailability(
        availability as YouTubeUnavailable,
        videoId: playable.videoId,
      );
    });

    deps.scheduleOpenSideEffects(
      openGeneration: gen,
      mediaId: mediaId,
      dexieTargetType: dexie,
    );

    await steps.run(
      'cancel position tracker',
      () => scope.positionTracker.cancel(),
    );

    final swapped = await steps.run(
      'ensure engine for playable source',
      () => scope.ensureEngineForPlayableSource(
        playable: playable,
        openGeneration: gen,
      ),
    );

    final engine = scope.activeEngine;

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

    final persistedFuture = deps.db().echoSessionDao.getLatestForTarget(
      dexie,
      mediaId,
    )..ignore();

    await steps.run(
      'open engine with retry',
      () => scope.openEngineWithRetry(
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
      () => deps.preferences().applyCurrentToEngine(),
      limit: engineCommandTimeout,
    );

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

    if (options.restoreEcho && persisted != null && persisted.echoActive) {
      deps.echoMode().restoreFromSession(
        startLine: persisted.echoStartLine,
        endLine: persisted.echoEndLine,
        echoStartMs: persisted.echoStartMs ?? 0,
        echoEndMs: persisted.echoEndMs ?? 0,
      );
    } else {
      deps.echoMode().deactivate();
    }
    final echoRestored =
        options.restoreEcho && persisted != null && persisted.echoActive;
    final blurToRestore = options.restoreEcho && !echoRestored
        ? (persisted?.blurActive ?? false)
        : false;
    deps.blurMode().restoreFromSession(blurToRestore);
    if (blurToRestore && options.restoreEcho) {
      final validPersistedEcho =
          persisted != null &&
          persisted.echoStartLine >= 0 &&
          persisted.echoEndLine >= persisted.echoStartLine &&
          (persisted.echoEndMs ?? 0) > (persisted.echoStartMs ?? 0);
      if (validPersistedEcho) {
        deps.echoMode().restoreFromSession(
          startLine: persisted.echoStartLine,
          endLine: persisted.echoEndLine,
          echoStartMs: persisted.echoStartMs ?? 0,
          echoEndMs: persisted.echoEndMs ?? 0,
        );
      } else {
        final rows = await deps.db().transcriptDao.listForTarget(
          dexie,
          mediaId,
        );
        final lines = rows.isNotEmpty
            ? await decodeTimelineJsonGated(rows.first.timelineJson)
            : const <TranscriptLine>[];
        if (scope.isOpenStale(gen)) {
          throw const OpenSupersededException('decode blur echo timeline');
        }
        if (lines.isNotEmpty) {
          final posSec = posMs / 1000.0;
          final idx = indexOfActiveLine(lines, posSec);
          final safeIdx = idx >= 0 ? idx : 0;
          final line = lines[safeIdx];
          deps.echoMode().restoreFromSession(
            startLine: safeIdx,
            endLine: safeIdx,
            echoStartMs: line.startMs,
            echoEndMs: line.startMs + line.durationMs,
          );
        }
      }
    }

    final now = DateTime.now();
    scope.publishSession(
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

    scope.positionTracker.subscribe(
      openGeneration: gen,
      mediaId: mediaId,
      dexieTargetType: dexie,
    );

    if (playable is YoutubePlayableSource) {
      deps.scheduleYoutubeMetadata(
        openGeneration: gen,
        mediaId: mediaId,
        engine: engine,
      );
    }

    if (kind == MediaKind.video && video != null && engine is PosterCapture) {
      deps.posterService().scheduleCapture(
        mediaId: mediaId,
        video: video,
        restoredPositionMs: posMs,
        gen: gen,
        currentOpenGeneration: () => scope.openGeneration,
        currentSessionMediaId: () => scope.session?.mediaId,
        sessionDurationSeconds: () => scope.session?.durationSeconds,
        activeEngine: engine,
        onSessionThumbnail: (path) {
          final live = scope.session;
          if (live == null || live.mediaId != mediaId) {
            _openLog.fine(
              'dropping late poster thumbnail for $mediaId: live session is '
              '${live?.mediaId ?? 'null'}',
            );
            return;
          }
          scope.publishSession(live.copyWith(thumbnailUrl: path));
        },
      );
    }
  } on OpenSupersededException {
    return;
  }
}

Future<void> runPlayerOpenGuarded(
  PlayerOpenScope scope,
  String mediaId, {
  required void Function() onFailureResetSession,
  OpenMediaOptions options = OpenMediaOptions.defaults,
}) async {
  try {
    await runPlayerOpen(scope, mediaId, options: options);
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
