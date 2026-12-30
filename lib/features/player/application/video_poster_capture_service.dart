/// Best-effort JPEG poster for local video rows, preferring background FFmpeg
/// extraction so playback is never interrupted by a seek/screenshot bounce.
library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/utils/local_thumbnail.dart';
import 'package:enjoy_player/core/utils/remote_thumbnail_url.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/data/db/media_registry.dart';
import 'package:enjoy_player/data/files/ffmpeg_argv_runner.dart';
import 'package:enjoy_player/data/files/ffmpeg_media_probe.dart';
import 'package:enjoy_player/data/files/video_poster_extract.dart';
import 'package:enjoy_player/features/player/application/echo_mode_provider.dart';
import 'package:enjoy_player/features/player/application/player_engine.dart';
import 'package:enjoy_player/features/player/application/player_engine_capabilities.dart';

final _log = logNamed('VideoPosterCapture');

typedef PosterFrameExtractor =
    Future<Uint8List?> Function({
      required String localPath,
      required double seekSeconds,
    });

const Duration _kPosterExtractTimeout = Duration(seconds: 15);

Future<Uint8List?> _defaultExtractPosterFrame({
  required String localPath,
  required double seekSeconds,
}) async {
  final tempDir = await Directory.systemTemp.createTemp('enjoy_poster_');
  final outPath = '${tempDir.path}${Platform.pathSeparator}poster.jpg';
  try {
    final result = await runFfmpegArgv(
      args: [
        '-hide_banner',
        '-nostdin',
        '-y',
        '-ss',
        seekSeconds.toStringAsFixed(3),
        '-i',
        localPath,
        '-frames:v',
        '1',
        '-q:v',
        '3',
        '-f',
        'image2',
        outPath,
      ],
      failLabel: 'poster extract',
      cliBackend: FfmpegCliBackend.processStart,
      kitBackend: FfmpegKitBackend.async,
      timeout: _kPosterExtractTimeout,
      outputPath: outPath,
    );
    if (!result.succeeded) return null;
    final outFile = File(outPath);
    if (!await outFile.exists()) return null;
    final bytes = await outFile.readAsBytes();
    return bytes.isEmpty ? null : bytes;
  } on Object catch (e, st) {
    _log.fine('background poster extract failed', e, st);
    return null;
  } finally {
    try {
      if (await tempDir.exists()) await tempDir.delete(recursive: true);
    } on Object catch (e, st) {
      _log.fine('failed to delete temp poster dir ${tempDir.path}', e, st);
    }
  }
}

class VideoPosterCaptureService {
  VideoPosterCaptureService(
    this._ref, {
    PosterFrameExtractor? extractPosterFrame,
  }) : _extractPosterFrame = extractPosterFrame ?? _defaultExtractPosterFrame;

  final Ref _ref;
  final PosterFrameExtractor _extractPosterFrame;

  void scheduleCapture({
    required String mediaId,
    required VideoRow video,
    required int restoredPositionMs,
    required int gen,
    required int Function() currentOpenGeneration,
    required String? Function() currentSessionMediaId,
    required double? Function() sessionDurationSeconds,
    required PlayerEngine activeEngine,
    required void Function(String absoluteThumbPath) onSessionThumbnail,
  }) {
    if (isRemoteThumbnailUrl(video.thumbnailUrl)) return;

    unawaited(
      captureAndPersist(
        mediaId: mediaId,
        video: video,
        restoredPositionMs: restoredPositionMs,
        gen: gen,
        currentOpenGeneration: currentOpenGeneration,
        currentSessionMediaId: currentSessionMediaId,
        sessionDurationSeconds: sessionDurationSeconds,
        activeEngine: activeEngine,
        onSessionThumbnail: onSessionThumbnail,
      ),
    );
  }

  Future<String?> _resolveLocalVideoPath(VideoRow video) async {
    final rawUri = video.localUri;
    if (rawUri == null || rawUri.isEmpty) return null;
    final input = FfmpegMediaProbe.mediaInputForFfmpeg(rawUri);
    if (isNetworkMediaInput(input)) return null;
    if (!await File(input).exists()) return null;
    return input;
  }

  Future<void> captureAndPersist({
    required String mediaId,
    required VideoRow video,
    required int restoredPositionMs,
    required int gen,
    required int Function() currentOpenGeneration,
    required String? Function() currentSessionMediaId,
    required double? Function() sessionDurationSeconds,
    required PlayerEngine activeEngine,
    required void Function(String absoluteThumbPath) onSessionThumbnail,
  }) async {
    var soughtForPoster = false;
    int? posterTargetMs;
    var sawPosterSeekLanding = false;
    int? landedPositionMs;
    var userIntervened = false;
    var userPositionMoved = false;
    var userScrubbedAfterPosterSeek = false;
    const posterSeekMatchToleranceMs = 2000;
    StreamSubscription<bool>? playingSub;
    StreamSubscription<Duration>? positionSub;
    final PosterCapture? capture = switch (activeEngine) {
      PosterCapture posterCapture => posterCapture,
      _ => null,
    };
    bool shouldAbortLiveSeek() =>
        userIntervened ||
        userPositionMoved ||
        activeEngine.transportSnapshot.playing ||
        _ref.read(echoModeProvider).active;

    try {
      if (await resolveLocalThumbnailFile(video.thumbnailUrl) != null) return;
      if (restoredPositionMs == 0 && _ref.read(echoModeProvider).active) return;

      if (restoredPositionMs == 0) {
        if (activeEngine.transportSnapshot.playing) {
          userIntervened = true;
        }
        playingSub = activeEngine.playing.listen((playing) {
          if (playing) userIntervened = true;
        });
        positionSub = activeEngine.position.listen((pos) {
          final targetMs = posterTargetMs;
          if (targetMs == null) {
            if (pos > const Duration(milliseconds: 500)) {
              userPositionMoved = true;
            }
            return;
          }
          // After the poster seek lands, any movement away from the landed
          // frame (even within the initial keyframe tolerance) is a user scrub.
          if (sawPosterSeekLanding) {
            if (pos.inMilliseconds != landedPositionMs) {
              userScrubbedAfterPosterSeek = true;
            }
            return;
          }
          final distFromTarget = (pos.inMilliseconds - targetMs).abs();
          if (distFromTarget <= posterSeekMatchToleranceMs) {
            sawPosterSeekLanding = true;
            landedPositionMs = pos.inMilliseconds;
            return;
          }
          if (pos > const Duration(milliseconds: 500)) {
            userScrubbedAfterPosterSeek = true;
          }
        });
      }

      final sessionDur = sessionDurationSeconds();
      final durSec = video.durationSeconds > 0
          ? video.durationSeconds
          : (sessionDur != null && sessionDur > 0 ? sessionDur.floor() : 0);
      final posterSeconds = posterSeekSeconds(durSec > 0 ? durSec : null);

      Uint8List? bytes;
      final localPath = await _resolveLocalVideoPath(video);
      if (localPath != null) {
        bytes = await _extractPosterFrame(
          localPath: localPath,
          seekSeconds: posterSeconds,
        );
        if (gen != currentOpenGeneration()) return;
        if (currentSessionMediaId() != mediaId) return;
      }

      if (bytes == null || bytes.isEmpty) {
        final posterMs = (posterSeconds * 1000).round();
        final needSeekToPoster = restoredPositionMs == 0 && posterMs > 0;
        // Never disrupt live playback, scrubbing, or echo that started while
        // the background FFmpeg extract was running or timed out.
        if (needSeekToPoster && shouldAbortLiveSeek()) return;

        await Future<void>.delayed(const Duration(milliseconds: 450));
        if (gen != currentOpenGeneration()) return;
        if (currentSessionMediaId() != mediaId) return;

        if (needSeekToPoster) {
          if (shouldAbortLiveSeek()) return;
          posterTargetMs = posterMs;
          soughtForPoster = true;
          await activeEngine.seek(Duration(milliseconds: posterMs));
          await Future<void>.delayed(const Duration(milliseconds: 350));
          if (gen != currentOpenGeneration()) return;
          if (currentSessionMediaId() != mediaId) return;
        }

        bytes = await capture?.screenshot(format: 'image/jpeg');
        if (bytes == null || bytes.isEmpty) return;
        if (gen != currentOpenGeneration()) return;
      }

      final db = _ref.read(appDatabaseProvider);
      final latest = await MediaRegistry(db).getVideoById(mediaId);
      if (latest == null) return;
      if (isRemoteThumbnailUrl(latest.thumbnailUrl)) return;
      if (await resolveLocalThumbnailFile(latest.thumbnailUrl) != null) return;

      final outPath = await videoThumbnailPathForContentHash(
        posterStorageKeyHexForVideo(latest),
      );
      final f = File(outPath);
      await f.writeAsBytes(bytes, flush: true);
      final absoluteThumb = f.absolute.path;
      await MediaRegistry(db).updateVideoThumbnail(mediaId, absoluteThumb);

      if (gen == currentOpenGeneration() &&
          currentSessionMediaId() == mediaId) {
        onSessionThumbnail(absoluteThumb);
      }
    } on Object catch (e, st) {
      _log.fine('video poster capture failed', e, st);
    } finally {
      await playingSub?.cancel();
      await positionSub?.cancel();
      if (soughtForPoster &&
          gen == currentOpenGeneration() &&
          !userIntervened &&
          !userScrubbedAfterPosterSeek &&
          !activeEngine.transportSnapshot.playing &&
          !_ref.read(echoModeProvider).active) {
        try {
          await activeEngine.seek(Duration.zero);
        } on Object catch (e, st) {
          _log.warning(
            'video poster capture failed to restore seek-zero position',
            e,
            st,
          );
        }
      }
    }
  }
}

/// Injectable [VideoPosterCaptureService] for [PlayerController].
final videoPosterCaptureServiceProvider = Provider<VideoPosterCaptureService>((
  ref,
) {
  return VideoPosterCaptureService(ref);
});
