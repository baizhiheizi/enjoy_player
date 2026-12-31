/// Collapsible track sections, blocked-state copy, and skeleton loading for
/// [subtitle_track_picker_sheet_body].
library;

import 'dart:async';

import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/skeleton.dart';
import 'package:enjoy_player/features/auth/presentation/widgets/auth_required_callout.dart';
import 'package:enjoy_player/features/subscription/presentation/credits_failure_actions.dart';
import 'package:enjoy_player/features/transcript/application/transcript_repository_provider.dart';
import 'package:enjoy_player/features/transcript/domain/auto_translate.dart';
import 'package:enjoy_player/features/transcript/domain/transcript_track.dart';
import 'package:enjoy_player/features/transcript/presentation/subtitle_track_picker_helpers.dart';
import 'package:enjoy_player/features/transcript/presentation/subtitle_track_picker_sections.dart';
import 'package:enjoy_player/features/transcript/presentation/subtitle_track_picker_sheet_action_handlers.dart';
import 'package:enjoy_player/features/transcript/presentation/subtitle_track_picker_tiles.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

String? autoTranslateBlockedMessage(
  AppLocalizations l10n,
  AutoTranslateUiState state,
) {
  return switch (state.blockReason) {
    AutoTranslateBlockReason.signedOut =>
      l10n.subtitlesAutoTranslateBlockedSignedOut,
    AutoTranslateBlockReason.sameLanguage =>
      l10n.subtitlesAutoTranslateBlockedSameLanguage,
    AutoTranslateBlockReason.noPrimary =>
      l10n.subtitlesAutoTranslateBlockedNoPrimary,
    AutoTranslateBlockReason.credits =>
      state.creditsFailure != null
          ? creditsFailureMessage(state.creditsFailure!, l10n)
          : l10n.subtitlesAutoTranslateBlockedCredits,
    AutoTranslateBlockReason.auth =>
      l10n.subtitlesAutoTranslateBlockedSignedOut,
    AutoTranslateBlockReason.stalePrimary =>
      l10n.subtitlesAutoTranslateBlockedStalePrimary,
    null => null,
  };
}

Widget buildPrimaryTrackSection({
  required BuildContext context,
  required WidgetRef ref,
  required String mediaId,
  required EnjoyThemeTokens t,
  required AppLocalizations l10n,
  required List<TranscriptTrack> tracks,
  required String? primaryId,
  required bool inlineExpandedLists,
  required PickerSection? expandedSection,
  required ValueChanged<PickerSection> onToggleSection,
  required VoidCallback onCollapseSection,
}) {
  return CollapsibleTrackSection(
    title: l10n.subtitlesPrimary,
    isExpanded: expandedSection == PickerSection.primary,
    onToggle: () => onToggleSection(PickerSection.primary),
    inlineExpandedList: inlineExpandedLists,
    selectionLabel: () {
      final selected = findTrack(tracks, primaryId);
      return selected == null
          ? l10n.subtitlesNotSelected
          : trackLabel(selected);
    }(),
    selectedTrack: findTrack(tracks, primaryId),
    child: RadioGroup<String>(
      groupValue: primaryId,
      onChanged: (id) {
        if (id == null) return;
        onCollapseSection();
        unawaited(
          ref
              .read(transcriptRepositoryProvider)
              .setActiveTranscript(mediaId, id),
        );
      },
      child: Theme(
        data: trackPickerRadioTheme(context),
        child: Column(
          children: tracks
              .map(
                (track) => TrackOptionTile<String>(
                  value: track.id,
                  selected: primaryId == track.id,
                  track: track,
                  padding: trackOptionPadding(t),
                  onDelete: () =>
                      confirmAndDeleteTranscriptTrack(context, ref, track),
                ),
              )
              .toList(),
        ),
      ),
    ),
  );
}

Widget buildDialogSkeletonLoading(EnjoyThemeTokens t) {
  return SkeletonTickerHost(
    child: Padding(
      padding: EdgeInsets.all(sheetHorizontalPadding(t)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: List.generate(4, (i) {
          return Padding(
            padding: EdgeInsets.only(bottom: t.space12),
            child: SkeletonTranscriptRow(index: i),
          );
        }),
      ),
    ),
  );
}

Widget buildSecondaryTrackSection({
  required BuildContext context,
  required WidgetRef ref,
  required EnjoyThemeTokens t,
  required AppLocalizations l10n,
  required List<TranscriptTrack> tracks,
  required List<TranscriptTrack> translationTracks,
  required String? primaryId,
  required String? secondaryId,
  required bool inlineExpandedLists,
  required String? autoSelectionId,
  required String targetLanguage,
  required AutoTranslateUiState autoTranslateState,
  required bool signedIn,
  required PickerSection? expandedSection,
  required ValueChanged<PickerSection> onToggleSection,
  required VoidCallback onCollapseSection,
  required ValueChanged<String?> onSecondarySelected,
}) {
  final theme = Theme.of(context);
  final autoTranslateSelected =
      autoSelectionId != null && secondaryId == autoSelectionId;
  final blockedMessage = autoTranslateBlockedMessage(l10n, autoTranslateState);

  return CollapsibleTrackSection(
    title: l10n.subtitlesTranslation,
    isExpanded: expandedSection == PickerSection.secondary,
    onToggle: () => onToggleSection(PickerSection.secondary),
    inlineExpandedList: inlineExpandedLists,
    selectionLabel: () {
      if (autoTranslateSelected) {
        return targetLanguage.isEmpty
            ? l10n.subtitlesAutoTranslate
            : '${l10n.subtitlesAutoTranslate} (${targetLanguage.toUpperCase()})';
      }
      if (secondaryId == null) return l10n.subtitlesNone;
      final selected = findTrack(tracks, secondaryId);
      return selected == null
          ? l10n.subtitlesNotSelected
          : trackLabel(selected);
    }(),
    selectedTrack: autoTranslateSelected
        ? null
        : findTrack(tracks, secondaryId),
    child: RadioGroup<String?>(
      groupValue: secondaryId,
      onChanged: (id) {
        onCollapseSection();
        onSecondarySelected(id);
      },
      child: Theme(
        data: trackPickerRadioTheme(context),
        child: Column(
          children: [
            NoneOptionTile(
              padding: trackOptionPadding(t),
              label: l10n.subtitlesNone,
              selected: secondaryId == null,
            ),
            if (autoSelectionId != null)
              AutoTranslateOptionTile(
                value: autoSelectionId,
                selected: autoTranslateSelected,
                padding: trackOptionPadding(t),
                targetLanguage: targetLanguage,
                enabled: primaryId != null,
              ),
            if (blockedMessage != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: ShapeDecoration(
                    color: t.sunk,
                    shape: RoundedSuperellipseBorder(
                      borderRadius: BorderRadius.circular(t.radiusControl),
                      side: BorderSide(color: t.line),
                    ),
                  ),
                  child: Text(
                    blockedMessage,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: t.ink2,
                      height: 1.4,
                    ),
                  ),
                ),
              ),
            if (autoTranslateState.blockReason ==
                AutoTranslateBlockReason.credits)
              const Padding(
                padding: EdgeInsets.fromLTRB(12, 0, 12, 8),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: CreditsCtaButton(),
                ),
              ),
            if (!signedIn &&
                autoTranslateState.blockReason ==
                    AutoTranslateBlockReason.signedOut)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: AuthRequiredCallout(
                  surface: AuthRequiredSurface.lookupTranslation,
                ),
              ),
            ...translationTracks.map(
              (track) => TrackOptionTile<String?>(
                value: track.id,
                selected: secondaryId == track.id,
                track: track,
                padding: trackOptionPadding(t),
                onDelete: () =>
                    confirmAndDeleteTranscriptTrack(context, ref, track),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
