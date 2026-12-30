/// Extracts multi-select highlight clips, stores bilingual tracks, and
/// enqueues the saved audio for cloud sync.
library;

import 'dart:io';

import 'package:enjoy_player/core/application/app_language_catalog.dart';
import 'package:enjoy_player/core/ids/enjoy_ids.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/utils/youtube_video_identity.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/data/db/media_registry.dart';
import 'package:enjoy_player/data/db/media_registry_provider.dart';
import 'package:enjoy_player/data/db/media_target_resolver.dart';
import 'package:enjoy_player/data/db/transcript_row.dart';
import 'package:enjoy_player/data/files/ffmpeg_media_probe.dart';
import 'package:enjoy_player/data/files/file_storage.dart';
import 'package:enjoy_player/data/files/local_media_post_write.dart';
import 'package:enjoy_player/data/subtitle/transcript_timeline_codec.dart';
import 'package:enjoy_player/features/sync/application/sync_providers.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';
import 'package:enjoy_player/features/transcript/application/highlight_clip_ffmpeg_runner.dart';
import 'package:enjoy_player/features/transcript/application/highlight_clip_rebase.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

final _log = logNamed('transcript.highlight_clip');
const _uuid = Uuid();
const int _maxClipTitleLength = 48;

final class HighlightClipSaveResult {
  const HighlightClipSaveResult({
    required this.mediaId,
    required this.durationSeconds,
    required this.cueCount,
  });

  final String mediaId;
  final int durationSeconds;
  final int cueCount;
}

typedef HighlightClipFfmpegFn = Future<String> Function(
  HighlightClipFfmpegRequest request,
);
typedef HighlightClipSourceUriResolver = Future<String?> Function(
  AppDatabase db,
  String mediaId,
);
typedef HighlightClipTempDirResolver = Future<Directory> Function();

final highlightClipServiceProvider = Provider<HighlightClipService>(
  (ref) => HighlightClipService(
    readDb: () => ref.read(appDatabaseProvider),
    readRegistry: () => ref.read(mediaRegistryProvider),
    fileStorage: FileStorage(),
    enqueueSync: ref.read(syncEnqueueProvider),
  ),
);

class HighlightClipService {
  HighlightClipService({
    required this._readDb,
    required this._readRegistry,
    required this._fileStorage,
    this._enqueueSync,
    HighlightClipFfmpegFn? runFfmpeg,
    HighlightClipSourceUriResolver? resolveSourceUri,
    HighlightClipTempDirResolver? resolveTempDir,
  }) : _runFfmpeg = runFfmpeg ?? runHighlightClipFfmpeg,
       _resolveSourceUri = resolveSourceUri ?? resolvePlayableSourceUri,
       _resolveTempDir = resolveTempDir ?? getTemporaryDirectory;

  final AppDatabase Function() _readDb;
  final MediaRegistry Function() _readRegistry;
  final FileStorage _fileStorage;
  final SyncEnqueueFn? _enqueueSync;
  final HighlightClipFfmpegFn _runFfmpeg;
  final HighlightClipSourceUriResolver _resolveSourceUri;
  final HighlightClipTempDirResolver _resolveTempDir;

  Future<HighlightClipSaveResult> saveClip({
    required String sourceMediaId,
    required String signedInUserId,
    required String language,
    String? nativeLanguage,
    required List<HighlightClipSourceCue> cues,
  }) async {
    if (signedInUserId.trim().isEmpty) {
      throw const HighlightClipExportException(
        HighlightClipExportFailureReason.signInRequired,
      );
    }
    final plan = buildHighlightClipPlan(cues);
    if (plan.audioRanges.isEmpty || plan.primaryLines.isEmpty) {
      throw const HighlightClipExportException(
        HighlightClipExportFailureReason.invalidInput,
      );
    }

    final db = _readDb();
    final registry = _readRegistry();
    final sourceMedia = await registry.getById(sourceMediaId);
    final sourceUri = await _resolveSourceUri(db, sourceMediaId);
    if (sourceMedia == null || sourceUri == null || sourceUri.trim().isEmpty) {
      throw const HighlightClipExportException(
        HighlightClipExportFailureReason.sourceMissing,
      );
    }
    if (sourceMedia.provider == kProviderYoutube ||
        parseYoutubeVideoId(sourceUri) != null) {
      throw const HighlightClipExportException(
        HighlightClipExportFailureReason.sourceMissing,
        'youtube source unsupported',
      );
    }

    final tempRoot = await _resolveTempDir();
    final workDir = Directory(
      p.join(tempRoot.path, 'highlight_clip_${_uuid.v4()}'),
    );
    await workDir.create(recursive: true);
    try {
      final outputPath = p.join(workDir.path, 'clip.m4a');
      final writtenPath = await _runFfmpeg(
        HighlightClipFfmpegRequest(
          inputPath: FfmpegMediaProbe.mediaInputForFfmpeg(sourceUri),
          outputPath: outputPath,
          workDirPath: workDir.path,
          ranges: plan.audioRanges,
        ),
      );
      final audioBytes = await File(writtenPath).readAsBytes();
      if (audioBytes.isEmpty) {
        throw const HighlightClipExportException(
          HighlightClipExportFailureReason.emptyOutput,
        );
      }

      final title = _clipTitle(
        sourceTitle: sourceMedia.title,
        firstLine: plan.primaryLines.first.text,
      );
      final importResult = await _fileStorage.importBytes(
        audioBytes,
        extension: 'm4a',
        title: title,
      );
      final aid = enjoyLocalAudioAid(
        contentHashHex: importResult.contentHashHex,
        userId: signedInUserId,
      );
      final clipMediaId = enjoyAudioId(aid: aid);
      final existing = await registry.getAudioById(clipMediaId);
      final isUpdate = existing != null;
      final previousUri = existing?.localUri;
      final now = DateTime.now();
      final canonicalPrimary = canonicalMediaLanguageTag(language);
      final resolvedSecondary = _resolveSecondaryLanguage(
        primary: canonicalPrimary,
        nativeLanguage: nativeLanguage,
      );
      final durationSeconds = _clipDurationSeconds(plan.totalDurationMs);

      final primaryTimelineJson = await encodeTimelineJsonGated(
        plan.primaryLines,
      );
      final secondaryTimelineJson = plan.secondaryLines.isNotEmpty
          ? await encodeTimelineJsonGated(plan.secondaryLines)
          : null;

      await db.transaction(() async {
        await registry.upsertAudio(
          AudioRow(
            id: clipMediaId,
            aid: aid,
            provider: 'craft',
            title: title,
            description: plan.combinedPrimaryText,
            thumbnailUrl: null,
            durationSeconds: durationSeconds,
            language: canonicalPrimary,
            translationKey: secondaryTimelineJson != null
                ? resolvedSecondary
                : canonicalPrimary,
            sourceText: plan.combinedBilingualText,
            voice: null,
            source: 'highlight-clip',
            localUri: importResult.fileUri,
            md5: importResult.contentHashHex,
            size: importResult.fileSize,
            localMtimeMs: importResult.mtimeMs,
            mediaUrl: existing?.mediaUrl,
            syncStatus: 'pending',
            serverUpdatedAt: existing?.serverUpdatedAt,
            createdAt: existing?.createdAt ?? now,
            updatedAt: now,
          ),
        );

        await db.transcriptDao.upsert(
          buildTranscriptRow(
            id: enjoyTranscriptId(
              targetType: 'Audio',
              targetId: clipMediaId,
              language: canonicalPrimary,
              source: 'user',
            ),
            targetType: 'Audio',
            targetId: clipMediaId,
            language: canonicalPrimary,
            source: 'user',
            label: title,
            timelineJson: primaryTimelineJson,
            createdAt: now,
          ),
        );

        if (secondaryTimelineJson != null) {
          await db.transcriptDao.upsert(
            buildTranscriptRow(
              id: enjoyTranscriptId(
                targetType: 'Audio',
                targetId: clipMediaId,
                language: resolvedSecondary,
                source: 'user',
              ),
              targetType: 'Audio',
              targetId: clipMediaId,
              language: resolvedSecondary,
              source: 'user',
              label: title,
              timelineJson: secondaryTimelineJson,
              createdAt: now,
            ),
          );
        }
      });

      await finalizeLocalMediaWrite(
        db: db,
        storage: _fileStorage,
        id: clipMediaId,
        entityType: SyncEntityType.audio,
        previousUri: previousUri,
        currentUri: importResult.fileUri,
        durationProbeInput: importResult.localPath,
        isUpdate: isUpdate,
        enqueueSync: _enqueueSync,
      );

      return HighlightClipSaveResult(
        mediaId: clipMediaId,
        durationSeconds: durationSeconds,
        cueCount: plan.primaryLines.length,
      );
    } finally {
      await _deleteDirectoryQuietly(workDir);
    }
  }

  Future<void> _deleteDirectoryQuietly(Directory dir) async {
    try {
      if (await dir.exists()) await dir.delete(recursive: true);
    } on Object catch (e) {
      _log.fine('highlight clip temp dir cleanup failed: $e');
    }
  }
}

int _clipDurationSeconds(int totalDurationMs) {
  if (totalDurationMs <= 0) return 0;
  final rounded = (totalDurationMs / 1000.0).round();
  return rounded > 0 ? rounded : 1;
}

String _resolveSecondaryLanguage({
  required String primary,
  String? nativeLanguage,
}) {
  final raw = nativeLanguage?.trim() ?? '';
  final canonical = raw.isEmpty ? 'und' : canonicalMediaLanguageTag(raw);
  if (canonical == primary) return '$canonical-2';
  return canonical;
}

String _clipTitle({required String sourceTitle, required String firstLine}) {
  final cleanFirst = firstLine.replaceAll(RegExp(r'\s+'), ' ').trim();
  final base = cleanFirst.isNotEmpty ? cleanFirst : sourceTitle.trim();
  if (base.isEmpty) return 'Clip';
  if (base.length <= _maxClipTitleLength) return base;
  return '${base.substring(0, _maxClipTitleLength).trim()}…';
}
