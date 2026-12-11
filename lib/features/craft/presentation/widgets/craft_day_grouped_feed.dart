/// Day-grouped Craft entry cards with localized day headers.
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_controller.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_state.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/presentation/craft_mini_echo_assessment.dart';
import 'package:enjoy_player/features/craft/presentation/craft_screen_day_header.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_entry_card.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_top_controls.dart';
import 'package:enjoy_player/features/hotkeys/presentation/hotkey_tooltip_label.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

class CraftDayGroupedFeed extends ConsumerWidget {
  const CraftDayGroupedFeed({
    required this.feed,
    required this.state,
    required this.isWide,
    this.todayCount = 0,
    this.onEchoToday,
    super.key,
  });

  final List<CraftEntryModel> feed;
  final CraftEntriesState state;
  final bool isWide;
  final int todayCount;
  final VoidCallback? onEchoToday;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final widgets = <Widget>[];
    String? lastDayHeader;
    final ctrl = ref.read(craftEntriesControllerProvider.notifier);
    final now = DateTime.now();

    for (final entry in feed) {
      final header = craftDayHeaderFor(context, entry.createdAt, l10n);
      if (header != lastDayHeader) {
        lastDayHeader = header;
        final isTodayHeader = craftIsSameLocalDay(entry.createdAt, now);
        final headerText = isTodayHeader && todayCount > 0
            ? l10n.craftDayCountLabel(header, todayCount)
            : header;
        widgets.add(
          Padding(
            padding: EdgeInsets.only(
              top: widgets.isEmpty ? 0 : t.space16,
              bottom: t.space8,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    headerText,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: t.ink3,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (isTodayHeader &&
                    !isWide &&
                    onEchoToday != null &&
                    !state.isDailyEchoActive)
                  CraftDailyEchoPill(
                    label: l10n.craftEchoToday(todayCount),
                    onTap: onEchoToday!,
                  ),
              ],
            ),
          ),
        );
      }

      final isFocused = state.effectiveFocusedEntryId == entry.id;
      final isDailyFocused = state.currentDailyEchoId == entry.id;
      final dimmed = state.isDailyEchoActive && !isFocused && !isDailyFocused;
      final isRecordingOther =
          (state.recordingEchoEntryId != null &&
              state.recordingEchoEntryId != entry.id) ||
          (state.startingEchoEntryId != null &&
              state.startingEchoEntryId != entry.id);
      final isEchoBusy =
          state.isCapturing ||
          state.isStartingCapture ||
          state.assessingEchoEntryId != null ||
          isRecordingOther;

      widgets.add(
        Padding(
          padding: EdgeInsets.only(bottom: t.space12),
          child: AnimatedOpacity(
            duration: t.motionFast,
            opacity: dimmed ? 0.45 : 1.0,
            child: CraftEntryCard(
              key: ValueKey('craft-entry-${entry.id}'),
              entry: entry,
              isPlaying: state.playingEntryId == entry.id,
              playingSpeed: state.playingSpeed,
              isLoadingAudio: state.loadingAudioEntryId == entry.id,
              isRecordingEcho: state.recordingEchoEntryId == entry.id,
              isAssessingEcho:
                  state.assessingEchoEntryId == entry.id ||
                  state.startingEchoEntryId == entry.id,
              isEchoBusy: isEchoBusy,
              isDailyEchoFocused: isDailyFocused,
              isFocused: isFocused,
              isPlayingTake: state.playingTakeEntryId == entry.id,
              isWide: isWide,
              showIpa: state.showIpa,
              streamingStatus: entry.isStreaming ? state.streamingStatus : null,
              miniEchoFeedback: miniEchoFeedbackFor(state, entry),
              playTooltip: hotkeyTooltipLabel(
                ref,
                'craft.togglePlay',
                l10n.hotkeysDescTogglePlay,
              ),
              recordTooltip: hotkeyTooltipLabel(
                ref,
                'craft.toggleRecording',
                l10n.craftMiniEchoTooltip,
              ),
              replayTooltip: hotkeyTooltipLabel(
                ref,
                'craft.playRecording',
                l10n.assessmentPlayMyRecording,
              ),
              assessmentTooltip: hotkeyTooltipLabel(
                ref,
                'craft.toggleAssessment',
                l10n.assessmentView,
              ),
              onFocus: () => ctrl.focusEntry(entry.id),
              onPlay: () => unawaited(ctrl.togglePlay(entry, speed: 1.0)),
              onPlaySlow: () => unawaited(ctrl.togglePlay(entry, speed: 0.85)),
              onSelectVariant: (v) => unawaited(ctrl.switchVariant(entry, v)),
              onToggleMiniEcho: () {
                if (state.recordingEchoEntryId == entry.id) {
                  unawaited(ctrl.stopMiniEchoAndAssess(entry));
                } else {
                  unawaited(ctrl.startMiniEcho(entry));
                }
              },
              onCancelMiniEcho: () => unawaited(ctrl.cancelMiniEcho(entry.id)),
              onToggleTakePlayback: () =>
                  unawaited(ctrl.toggleTakePlayback(entry)),
              onViewAssessment: (initialWordIndex) => unawaited(
                showCraftMiniEchoAssessmentFromWidgetRef(
                  context: context,
                  ref: ref,
                  entry: entry,
                  initialSelectedWordIndex: initialWordIndex,
                ),
              ),
              onSaveChunk: (h) => ctrl.saveHighlightChunk(entry, h),
              onEditSource: (text) =>
                  ctrl.updateSourceAndReRewrite(entry, text),
              onDelete: () {
                unawaited(ctrl.softDeleteEntry(entry));
                AppNotice.info(
                  context,
                  l10n.craftEntryDeletedUndo,
                  action: (
                    label: l10n.craftUndoAction,
                    onPressed: () => unawaited(ctrl.undoDelete(entry.id)),
                  ),
                );
              },
            ),
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: widgets,
    );
  }
}
