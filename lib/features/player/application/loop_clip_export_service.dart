/// Application-layer orchestration for encoding the active Echo loop as a clip.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'package:enjoy_player/core/riverpod/async_value_x.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/data/db/media_registry.dart';
import 'package:enjoy_player/data/db/media_registry_provider.dart';
import 'package:enjoy_player/data/db/media_target_resolver.dart';
import 'package:enjoy_player/data/files/ffmpeg_media_probe.dart';
import 'package:enjoy_player/data/subtitle/transcript_line.dart';
import 'package:enjoy_player/features/library/domain/media.dart';
import 'package:enjoy_player/features/player/application/echo_mode_provider.dart';
import 'package:enjoy_player/features/player/application/loop_clip_export_plan.dart';
import 'package:enjoy_player/features/player/application/loop_clip_export_runner.dart';
import 'package:enjoy_player/features/player/application/player_controller.dart';
import 'package:enjoy_player/features/transcript/application/transcript_lines_provider.dart';

final class LoopClipExportArtifact {
  const LoopClipExportArtifact({
    required this.writtenPath,
    required this.fileName,
    required this.video,
  });

  final String writtenPath;
  final String fileName;
  final bool video;
}

final loopClipExportServiceProvider = Provider<LoopClipExportService>(
  (ref) => LoopClipExportService(
    readDb: () => ref.read(appDatabaseProvider),
    readRegistry: () => ref.read(mediaRegistryProvider),
    readEcho: () => ref.read(echoModeProvider),
    readTranscriptLines: (mediaId) =>
        ref.read(transcriptLinesForMediaProvider(mediaId)).valueOrNull,
    readDurationSeconds: () =>
        ref.read(playerControllerProvider)?.durationSeconds,
  ),
);

class LoopClipExportService {
  LoopClipExportService({
    required this._readDb,
    required this._readRegistry,
    required this._readEcho,
    required this._readTranscriptLines,
    required this._readDurationSeconds,
  });

  final AppDatabase Function() _readDb;
  final MediaRegistry Function() _readRegistry;
  final EchoState Function() _readEcho;
  final List<TranscriptLine>? Function(String mediaId) _readTranscriptLines;
  final double? Function() _readDurationSeconds;

  /// Encodes the active Echo loop clip for [mediaId], returning `null` if the
  /// media, source URI, or loop window cannot be resolved.
  Future<LoopClipExportArtifact?> exportLoopClip(String mediaId) async {
    final db = _readDb();
    final registry = _readRegistry();
    final echo = _readEcho();
    final lines = _readTranscriptLines(mediaId);
    final durationSeconds = _readDurationSeconds();

    final media = await registry.getById(mediaId);
    final sourceUri = await resolvePlayableSourceUri(db, mediaId);
    if (media == null || sourceUri == null) return null;

    final window = resolveLoopClipRange(
      echo,
      lines: lines,
      durationSeconds: durationSeconds,
    );
    if (window == null) return null;

    final video = media.kind == MediaKind.video;
    final fileName = loopClipFileName(
      title: media.title,
      video: video,
      window: window,
    );

    final tempDir = await getTemporaryDirectory();
    final written = await const LoopClipExportRunner().export(
      LoopClipExportRequest(
        inputPath: FfmpegMediaProbe.mediaInputForFfmpeg(sourceUri),
        outputPath: p.join(tempDir.path, fileName),
        startSeconds: window.start,
        durationSeconds: window.end - window.start,
        video: video,
      ),
    );
    return LoopClipExportArtifact(
      writtenPath: written,
      fileName: fileName,
      video: video,
    );
  }
}
