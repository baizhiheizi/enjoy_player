/// Reactive subtitle lines for the active primary and secondary transcripts.
///
/// All of the lines orchestration (active-row-only fetch, size-gated isolate
/// preload, merge + distinct) lives behind
/// `TranscriptRepository.watchPrimaryLines` / `watchSecondaryLines`; these
/// providers bind the streams to Riverpod and hand over the shared per-media
/// target-type resolution so one media open pays the lookup once.
library;

import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/data/db/dexie_target_type_provider.dart';
import 'package:enjoy_player/domain/transcript_line.dart';
import 'package:enjoy_player/features/transcript/application/transcript_repository_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Lines for the primary (shadow-reading) transcript.
final transcriptLinesForMediaProvider = StreamProvider.autoDispose
    .family<List<TranscriptLine>, String>((ref, mediaId) {
      final repo = ref.watch(transcriptRepositoryProvider);
      return repo.watchPrimaryLines(
        mediaId,
        targetTypeFuture: ref.watch(
          dexieTargetTypeForMediaProvider(mediaId).future,
        ),
      );
    });

/// Lines for the secondary (translation) transcript.
final secondaryTranscriptLinesForMediaProvider = StreamProvider.autoDispose
    .family<List<TranscriptLine>, String>((ref, mediaId) {
      final repo = ref.watch(transcriptRepositoryProvider);
      return repo.watchSecondaryLines(
        mediaId,
        targetTypeFuture: ref.watch(
          dexieTargetTypeForMediaProvider(mediaId).future,
        ),
      );
    });

/// Whether the media has any transcript row (cheap; no cue JSON decode).
final transcriptHasLinesForMediaProvider = StreamProvider.autoDispose
    .family<bool, String>((ref, mediaId) {
      if (mediaId.isEmpty) return Stream.value(false);
      final db = ref.watch(appDatabaseProvider);
      return Stream.fromFuture(
        ref.watch(dexieTargetTypeForMediaProvider(mediaId).future),
      ).asyncExpand((tt) {
        if (tt == null) return Stream.value(false);
        return db.transcriptDao.watchExistsForTarget(tt, mediaId);
      });
    });
