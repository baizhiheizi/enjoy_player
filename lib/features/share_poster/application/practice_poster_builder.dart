/// Loads local Drift + library data into [PracticePosterData].
library;

import 'dart:typed_data';

import 'package:enjoy_player/core/echo/echo_state.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/data/db/media_registry.dart';
import 'package:enjoy_player/domain/transcript_line.dart';
import 'package:enjoy_player/features/library/domain/media.dart';
import 'package:enjoy_player/features/library/domain/media_thumbnail.dart';
import 'package:enjoy_player/features/share_poster/domain/practice_poster_data.dart';
import 'package:enjoy_player/features/transcript/application/echo_region_bounds.dart';
import 'package:enjoy_player/features/transcript/application/transcript_repository_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Application-layer loader keeping `appDatabaseProvider` out of presentation.
final practicePosterDataLoaderProvider =
    Provider<
      Future<PracticePosterData?> Function({
        required String mediaId,
        EchoState? echo,
        Uint8List? echoCoverBytes,
      })
    >(
      (ref) =>
          ({required mediaId, echo, echoCoverBytes}) => buildPracticePosterData(
            db: ref.read(appDatabaseProvider),
            transcriptRepo: ref.read(transcriptRepositoryProvider),
            mediaId: mediaId,
            echo: echo,
            echoCoverBytes: echoCoverBytes,
          ),
    );

Future<List<TranscriptLine>> primaryTranscriptLinesForMedia({
  required AppDatabase db,
  required TranscriptRepository transcriptRepo,
  required String targetType,
  required String mediaId,
}) async {
  final (echo, rows) = await (
    db.echoSessionDao.getLatestForTarget(targetType, mediaId),
    db.transcriptDao.listForTarget(targetType, mediaId),
  ).wait;
  return _decodeActiveTranscriptLines(
    transcriptRepo: transcriptRepo,
    echo: echo,
    rows: rows,
  );
}

Future<List<TranscriptLine>> _decodeActiveTranscriptLines({
  required TranscriptRepository transcriptRepo,
  required EchoSessionRow? echo,
  required List<TranscriptRow> rows,
}) async {
  final activeId = echo?.transcriptId;
  if (activeId == null) return const [];
  for (final r in rows) {
    if (r.id == activeId) {
      return transcriptRepo.linesForRow(r);
    }
  }
  return const [];
}

/// Builds poster data for [mediaId], or `null` when media is missing.
Future<PracticePosterData?> buildPracticePosterData({
  required AppDatabase db,
  required TranscriptRepository transcriptRepo,
  required String mediaId,
  EchoState? echo,
  Uint8List? echoCoverBytes,
}) async {
  final media = await MediaRegistry(db).getById(mediaId);
  if (media == null) return null;

  final targetType = media.dexieTargetType;
  final (recordings, echoRow, transcriptRows) = await (
    db.recordingDao.listRecordingsForTarget(
      targetType: targetType,
      targetId: mediaId,
    ),
    db.echoSessionDao.getLatestForTarget(targetType, mediaId),
    db.transcriptDao.listForTarget(targetType, mediaId),
  ).wait;
  if (recordings.isEmpty) return null;

  final lines = await _decodeActiveTranscriptLines(
    transcriptRepo: transcriptRepo,
    echo: echoRow,
    rows: transcriptRows,
  );

  final stats = computePracticePosterStats(
    recordings: recordings,
    lines: lines,
  );
  final activeEcho = echo != null
      ? activeEchoForTranscript(echo, lines.length)
      : null;
  final quote = resolvePracticePosterQuote(
    lines: lines,
    recordings: recordings,
    echoStartLineIndex: activeEcho?.startLineIndex,
    echoEndLineIndex: activeEcho?.endLineIndex,
  );

  final netThumb = networkThumbnailForMedia(media);
  final localFile = await resolveLocalThumbnailFileForMedia(media);

  return PracticePosterData(
    title: media.title,
    coverSeed: media.coverSeed,
    isVideo: media.kind == MediaKind.video,
    echoCoverBytes: echoCoverBytes,
    localThumbnailPath: localFile?.path,
    networkThumbnailUrl: netThumb,
    quote: quote,
    takes: stats.takes,
    sentencesPracticed: stats.sentencesPracticed,
    spokenDurationMs: stats.spokenDurationMs,
  );
}
