/// Widget composition for the subtitle track picker sheet body: header,
/// track lists, loading skeletons, and error state.
library;

import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/editorial_header.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/skeleton.dart';
import 'package:enjoy_player/domain/subtitle/transcript_display_readiness.dart';
import 'package:enjoy_player/features/transcript/application/all_transcripts_provider.dart';
import 'package:enjoy_player/features/transcript/domain/auto_translate.dart';
import 'package:enjoy_player/features/transcript/domain/transcript_track.dart';
import 'package:enjoy_player/features/transcript/presentation/subtitle_track_picker_actions.dart';
import 'package:enjoy_player/features/transcript/presentation/subtitle_track_picker_helpers.dart';
import 'package:enjoy_player/features/transcript/presentation/subtitle_track_picker_primitives.dart';
import 'package:enjoy_player/features/transcript/presentation/subtitle_track_picker_sheet_sections.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_actions.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_display_settings_sheet.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

export 'subtitle_track_picker_sheet_sections.dart'
    show buildDialogSkeletonLoading;

List<Widget> buildTrackListBody({
  required BuildContext context,
  required WidgetRef ref,
  required String mediaId,
  required EnjoyThemeTokens t,
  required AppLocalizations l10n,
  required List<TranscriptTrack> tracks,
  required String? primaryId,
  required String? secondaryId,
  required bool isFetching,
  required bool inlineExpandedLists,
  required String? autoSelectionId,
  required String targetLanguage,
  required AutoTranslateUiState autoTranslateState,
  required bool signedIn,
  required TranscriptDisplayReadiness readiness,
  required PickerSection? expandedSection,
  required ValueChanged<PickerSection> onToggleSection,
  required VoidCallback onCollapseSection,
  required ValueChanged<String?> onSecondarySelected,
}) {
  final theme = Theme.of(context);
  final translationTracks = tracks
      .where((track) => track.source != 'ai')
      .toList();

  return [
    Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
      child: EnjoyOverline(l10n.subtitlesSectionSubtitles),
    ),
    if (isFetching)
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
        child: Row(
          children: [
            LoadingIcon(size: 18, color: theme.colorScheme.primary),
            SizedBox(width: t.space12),
            Expanded(
              child: Text(
                l10n.transcriptFetchingSubtitles,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    if (tracks.isEmpty)
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
        child: Text(
          l10n.noTranscriptHint,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: t.ink2,
            height: 1.45,
          ),
        ),
      )
    else
      buildPrimaryTrackSection(
        context: context,
        ref: ref,
        mediaId: mediaId,
        t: t,
        l10n: l10n,
        tracks: tracks,
        primaryId: primaryId,
        inlineExpandedLists: inlineExpandedLists,
        expandedSection: expandedSection,
        onToggleSection: onToggleSection,
        onCollapseSection: onCollapseSection,
      ),
    buildSecondaryTrackSection(
      context: context,
      ref: ref,
      t: t,
      l10n: l10n,
      tracks: tracks,
      translationTracks: translationTracks,
      primaryId: primaryId,
      secondaryId: secondaryId,
      inlineExpandedLists: inlineExpandedLists,
      autoSelectionId: autoSelectionId,
      targetLanguage: targetLanguage,
      autoTranslateState: autoTranslateState,
      signedIn: signedIn,
      expandedSection: expandedSection,
      onToggleSection: onToggleSection,
      onCollapseSection: onCollapseSection,
      onSecondarySelected: onSecondarySelected,
    ),
    const SubtitlePanelDivider(),
    TranscriptDisplaySettingsSection(
      mediaId: mediaId,
      readiness: readiness,
      actionsBelow: !inlineExpandedLists,
    ),
    if (inlineExpandedLists)
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
        child: Text(
          l10n.subtitlesManageFromMore,
          style: theme.textTheme.bodySmall?.copyWith(
            fontSize: 12.5,
            height: 1.45,
            color: t.ink3,
          ),
        ),
      )
    else ...[
      const SubtitlePanelDivider(),
      TranscriptActionsList(
        actions: watchTranscriptActions(ref, l10n, mediaId),
      ),
    ],
  ];
}

Widget buildSheetHeader(BuildContext context, EnjoyThemeTokens t) {
  final l10n = AppLocalizations.of(context)!;
  return Padding(
    padding: const EdgeInsets.fromLTRB(20, 4, 12, 4),
    child: Row(
      children: [
        Expanded(
          child: Text(
            l10n.subtitlesPanelTitle,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: t.ink,
            ),
          ),
        ),
        EnjoyIconButton(
          icon: EnjoyIcons.close,
          tooltip: MaterialLocalizations.of(context).closeButtonLabel,
          variant: EnjoyButtonVariant.ghost,
          onPressed: () => Navigator.pop(context),
        ),
      ],
    ),
  );
}

Widget buildTracksContent({
  required BuildContext context,
  required WidgetRef ref,
  required String mediaId,
  required ScrollController scrollCtrl,
  required EnjoyThemeTokens t,
  required AppLocalizations l10n,
  required AsyncValue<List<TranscriptTrack>> tracksAsync,
  required bool isDialog,
  required bool isFetching,
  required String? primaryId,
  required String? secondaryId,
  required String? autoSelectionId,
  required String targetLanguage,
  required AutoTranslateUiState autoTranslateState,
  required bool signedIn,
  required TranscriptDisplayReadiness readiness,
  required PickerSection? expandedSection,
  required ValueChanged<PickerSection> onToggleSection,
  required VoidCallback onCollapseSection,
  required ValueChanged<String?> onSecondarySelected,
}) {
  final cs = Theme.of(context).colorScheme;

  Widget whenData(List<TranscriptTrack> tracks) {
    final body = buildTrackListBody(
      context: context,
      ref: ref,
      mediaId: mediaId,
      t: t,
      l10n: l10n,
      tracks: tracks,
      primaryId: primaryId,
      secondaryId: secondaryId,
      isFetching: isFetching,
      inlineExpandedLists: isDialog,
      autoSelectionId: autoSelectionId,
      targetLanguage: targetLanguage,
      autoTranslateState: autoTranslateState,
      signedIn: signedIn,
      readiness: readiness,
      expandedSection: expandedSection,
      onToggleSection: onToggleSection,
      onCollapseSection: onCollapseSection,
      onSecondarySelected: onSecondarySelected,
    );

    if (isDialog) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: body,
      );
    }

    return ListView(
      controller: scrollCtrl,
      padding: EdgeInsets.only(
        bottom: t.space16 + MediaQuery.paddingOf(context).bottom,
      ),
      children: body,
    );
  }

  return tracksAsync.when(
    data: whenData,
    loading: () => isDialog
        ? buildDialogSkeletonLoading(t)
        : SkeletonTranscript(lineCount: 12, controller: scrollCtrl),
    error: (error, _) {
      final errorBody = [
        SizedBox(height: t.space24),
        Icon(EnjoyIcons.error, size: 40, color: cs.error),
        SizedBox(height: t.space12),
        Text(
          l10n.transcriptErrorFriendlyTitle,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        SizedBox(height: t.space8),
        Text(
          l10n.transcriptErrorFriendlyHint,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: cs.onSurfaceVariant),
        ),
        SizedBox(height: t.space16),
        EnjoyButton.tonal(
          onPressed: () =>
              ref.invalidate(allTranscriptsForMediaProvider(mediaId)),
          child: Text(l10n.retry),
        ),
      ];

      if (isDialog) {
        return Padding(
          padding: EdgeInsets.all(sheetHorizontalPadding(t)),
          child: Column(mainAxisSize: MainAxisSize.min, children: errorBody),
        );
      }

      return ListView(
        controller: scrollCtrl,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.all(sheetHorizontalPadding(t)),
        children: errorBody,
      );
    },
  );
}
