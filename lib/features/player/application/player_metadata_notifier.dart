/// Patches in-flight [PlaybackSession] metadata and reacts to media detail edits.
library;

import 'dart:async';

import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:enjoy_player/core/application/app_language_catalog.dart';
import 'package:enjoy_player/core/riverpod/async_value_x.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/library/domain/media.dart';
import 'package:enjoy_player/features/player/application/player_controller.dart';
import 'package:enjoy_player/features/transcript/application/all_transcripts_provider.dart';
import 'package:enjoy_player/features/transcript/application/transcript_fetch_controller.dart';
import 'package:enjoy_player/features/transcript/application/transcript_lines_provider.dart';
import 'package:enjoy_player/features/transcript/application/video_row_for_media_provider.dart';

part 'player_metadata_notifier.g.dart';

/// Applies lazy metadata refreshes and detail edits to the open player session.
///
/// A state-less service (issue #668): it holds no state of its own, so it is
/// exposed by a plain keepAlive [Provider] rather than a `void build()`
/// notifier wearing dummy state.
@Riverpod(keepAlive: true)
PlayerMetadataService playerMetadata(Ref ref) => PlayerMetadataService(ref);

class PlayerMetadataService {
  PlayerMetadataService(this.ref);

  final Ref ref;

  /// Updates session chrome when [mediaId] (and optional [openGeneration])
  /// still match the open session.
  void patchIfCurrent({
    required String mediaId,
    int? openGeneration,
    String? title,
    String? thumbnailUrl,
    String? language,
  }) {
    final controller = ref.read(playerControllerProvider.notifier);
    if (openGeneration != null && controller.openGeneration != openGeneration) {
      return;
    }
    final session = ref.read(playerControllerProvider);
    if (session?.mediaId != mediaId) return;
    controller.applySessionPatch(
      session!.copyWith(
        mediaTitle: title,
        thumbnailUrl: thumbnailUrl,
        language: language,
      ),
    );
  }

  /// Updates the open session's language to [language] when [mediaId] matches
  /// and the session's current language is still unknown (`und` / invalid).
  void patchLanguageIfUnknown({
    required String mediaId,
    required String language,
  }) {
    final session = ref.read(playerControllerProvider);
    if (session == null ||
        session.mediaId != mediaId ||
        !isUnknownMediaLanguageTag(session.language)) {
      return;
    }
    patchIfCurrent(mediaId: mediaId, language: language);
  }

  /// Patches the open player session after media details change and, when an
  /// open video's language changed while it still has no transcripts,
  /// invalidates cached video metadata and triggers a fresh transcript resolve.
  void applyMediaDetailsUpdate({
    required String mediaId,
    required MediaKind kind,
    String? title,
    String? language,
  }) {
    if (language != null &&
        ref.read(videoRowForMediaProvider(mediaId).exists)) {
      ref.invalidate(videoRowForMediaProvider(mediaId));
    }
    patchIfCurrent(mediaId: mediaId, title: title, language: language);
    if (language != null &&
        kind == MediaKind.video &&
        ref.read(playerControllerProvider)?.mediaId == mediaId &&
        ref.read(transcriptFetchCtrlProvider(mediaId).exists) &&
        ref.read(authCtrlProvider).valueOrNull is AuthSignedIn &&
        !_openMediaHasTranscripts(mediaId)) {
      unawaited(
        ref
            .read(transcriptFetchCtrlProvider(mediaId).notifier)
            .resolveAfterLanguageChange(signedIn: true),
      );
    }
  }

  bool _openMediaHasTranscripts(String mediaId) {
    if (ref.read(transcriptLinesForMediaProvider(mediaId).exists)) {
      final lines = ref
          .read(transcriptLinesForMediaProvider(mediaId))
          .valueOrNull;
      if (lines != null && lines.isNotEmpty) return true;
    }
    if (ref.read(allTranscriptsForMediaProvider(mediaId).exists)) {
      final tracks = ref
          .read(allTranscriptsForMediaProvider(mediaId))
          .valueOrNull;
      if (tracks != null && tracks.isNotEmpty) return true;
    }
    if (ref.read(transcriptHasLinesForMediaProvider(mediaId).exists)) {
      return ref
              .read(transcriptHasLinesForMediaProvider(mediaId))
              .valueOrNull ??
          false;
    }
    return false;
  }
}
