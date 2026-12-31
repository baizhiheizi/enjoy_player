/// The transcript actions (import, embedded subtitles, AI transcript, word
/// timings, cloud refresh, download) owned by the player's ⋯ More menu.
library;

import 'package:enjoy_player/core/routing/route_paths.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/data/db/video_row_for_media_provider.dart';
import 'package:enjoy_player/features/asr/presentation/asr_generation_launcher.dart';
import 'package:enjoy_player/features/player/application/player_controller.dart';
import 'package:enjoy_player/features/transcript/application/all_transcripts_provider.dart';
import 'package:enjoy_player/features/transcript/application/transcript_display_readiness_provider.dart';
import 'package:enjoy_player/features/transcript/application/transcript_enrichment_controller.dart';
import 'package:enjoy_player/features/transcript/application/transcript_lines_provider.dart';
import 'package:enjoy_player/features/transcript/presentation/download_transcript.dart';
import 'package:enjoy_player/features/transcript/presentation/import_subtitle_file.dart';
import 'package:enjoy_player/features/transcript/presentation/subtitle_track_picker_sheet_action_handlers.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_embedded_extract.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

enum TranscriptActionKind {
  edit,
  importFile,
  embeddedSubtitles,
  aiTranscript,
  wordTimings,
  refreshCloud,
  downloadTranscript,
}

class TranscriptAction {
  const TranscriptAction({
    required this.kind,
    required this.icon,
    required this.label,
    required this.run,
  });

  final TranscriptActionKind kind;
  final IconData icon;
  final String label;

  /// Runs the action against a mounted caller [BuildContext] and [WidgetRef]
  /// (so popup menus never hand a disposed menu ref to async flows).
  final Future<void> Function(BuildContext context, WidgetRef ref) run;

  Key get key => ValueKey('transcript-action-${kind.name}');
}

/// The transcript actions available for [mediaId] right now, in menu order.
List<TranscriptAction> watchTranscriptActions(
  WidgetRef ref,
  AppLocalizations l10n,
  String mediaId,
) {
  final isYoutube = ref
      .watch(videoRowForMediaProvider(mediaId))
      .maybeWhen(
        data: (row) => row?.provider == 'youtube',
        orElse: () => false,
      );
  final isVideo =
      ref.watch(playerControllerProvider.select((s) => s?.dexieTargetType)) ==
      'Video';
  final tracks =
      ref.watch(allTranscriptsForMediaProvider(mediaId)).value ?? const [];
  final hasTranscript =
      ref.watch(transcriptHasLinesForMediaProvider(mediaId)).value ?? false;
  final readiness = ref.watch(
    transcriptDisplayReadinessForMediaProvider(mediaId),
  );
  final enrich = ref.watch(transcriptEnrichmentControllerProvider(mediaId));
  final hasAiTrack = tracks.any((track) => track.source == 'ai');

  return [
    if (tracks.isNotEmpty)
      TranscriptAction(
        kind: TranscriptActionKind.edit,
        icon: EnjoyIcons.edit,
        label: l10n.playerMoreEditTranscript,
        run: (context, _) =>
            context.push(playerEditTranscriptRoutePath(mediaId)),
      ),
    if (!isYoutube)
      TranscriptAction(
        kind: TranscriptActionKind.importFile,
        icon: EnjoyIcons.fileUpload,
        label: l10n.playerMoreAddSubtitleFile,
        run: (context, callerRef) =>
            pickAndImportSubtitleFile(context, callerRef, mediaId),
      ),
    if (isVideo && !isYoutube)
      TranscriptAction(
        kind: TranscriptActionKind.embeddedSubtitles,
        icon: EnjoyIcons.subtitles,
        label: l10n.playerMoreUseEmbeddedSubtitles,
        run: (context, callerRef) => runEmbeddedSubtitleExtract(
          context: context,
          ref: callerRef,
          mediaId: mediaId,
        ),
      ),
    if (!isYoutube)
      TranscriptAction(
        kind: TranscriptActionKind.aiTranscript,
        icon: EnjoyIcons.waveform,
        label: hasAiTrack
            ? l10n.playerMoreTranscribeAgain
            : l10n.playerMoreCreateAiTranscript,
        run: (context, callerRef) =>
            launchAsrGeneration(context, callerRef, mediaId: mediaId),
      ),
    if (readiness.showEnrich && !enrich.isRunning)
      TranscriptAction(
        kind: TranscriptActionKind.wordTimings,
        icon: EnjoyIcons.magic,
        label: readiness.canTrustWordTimes
            ? l10n.playerMoreAddWordTimings
            : l10n.playerMoreAddIpa,
        run: (_, callerRef) => callerRef
            .read(transcriptEnrichmentControllerProvider(mediaId).notifier)
            .run(),
      ),
    TranscriptAction(
      kind: TranscriptActionKind.refreshCloud,
      icon: EnjoyIcons.cloudDownload,
      label: l10n.playerMoreRefreshFromCloud,
      run: (context, callerRef) =>
          refreshCloudTranscripts(context, callerRef, mediaId),
    ),
    if (hasTranscript)
      TranscriptAction(
        kind: TranscriptActionKind.downloadTranscript,
        icon: EnjoyIcons.download,
        label: l10n.playerMoreDownloadTranscript,
        run: (context, callerRef) =>
            downloadActiveTranscript(context, callerRef, mediaId),
      ),
  ];
}
