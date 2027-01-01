/// Step view for Home "Today's 5 minutes" sessions.
library;

import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_switch.dart';
import 'package:enjoy_player/features/today_five/domain/today_five_plan.dart';
import 'package:enjoy_player/features/today_five/presentation/today_five_blind_recall_view.dart';
import 'package:enjoy_player/features/today_five/presentation/today_five_step_chrome.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

export 'package:enjoy_player/features/today_five/presentation/today_five_summary_view.dart';

class TodayFiveStepView extends StatelessWidget {
  const TodayFiveStepView({
    required this.item,
    required this.stepIndex,
    required this.totalSteps,
    required this.mode,
    required this.onModeChanged,
    required this.onOpenSource,
    required this.onRecordAndAdvance,
    required this.onClose,
    this.isBlindActive = false,
    this.isBlindRevealed = false,
    this.hintUsed = false,
    this.isRecording = false,
    this.recordingElapsed = Duration.zero,
    this.micUnavailable = false,
    this.hasRecordedTake = false,
    this.isPlayingTake = false,
    this.isPlayingOriginal = false,
    this.isLoadingOriginal = false,
    this.onHint,
    this.onToggleRecord,
    this.onPeek,
    this.onTogglePlayTake,
    this.onTogglePlayOriginal,
    this.onRetry,
    this.onRemembered,
    super.key,
  });

  final TodayFiveItem item;
  final int stepIndex;
  final int totalSteps;
  final TodayFivePracticeMode mode;
  final ValueChanged<TodayFivePracticeMode> onModeChanged;
  final VoidCallback onOpenSource;
  final ValueChanged<TodayFiveOutcome> onRecordAndAdvance;
  final VoidCallback onClose;
  final bool isBlindActive;
  final bool isBlindRevealed;
  final bool hintUsed;
  final bool isRecording;
  final Duration recordingElapsed;
  final bool micUnavailable;
  final bool hasRecordedTake;
  final bool isPlayingTake;
  final bool isPlayingOriginal;
  final bool isLoadingOriginal;
  final VoidCallback? onHint;
  final VoidCallback? onToggleRecord;
  final VoidCallback? onPeek;
  final VoidCallback? onTogglePlayTake;
  final VoidCallback? onTogglePlayOriginal;
  final VoidCallback? onRetry;
  final VoidCallback? onRemembered;

  String _slotLabel(AppLocalizations l10n, TodayFiveSlotKind slot) =>
      switch (slot) {
        TodayFiveSlotKind.yesterday => l10n.todayFiveSlotYesterday,
        TodayFiveSlotKind.struggle => l10n.todayFiveSlotStruggle,
        TodayFiveSlotKind.fresh => l10n.todayFiveSlotFresh,
        TodayFiveSlotKind.sampleFallback => l10n.todayFiveSlotSample,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final isListenOnly = mode == TodayFivePracticeMode.listenOnly;
    final isMasked = isBlindActive && !isBlindRevealed;
    final canOpenSource =
        item.isSample || item.mediaId != null || item.craftEntryId != null;
    final chunk = item.reusableChunk?.trim();
    final hasChunk = chunk != null && chunk.isNotEmpty;
    final showPlayOriginal = !isMasked && onTogglePlayOriginal != null;
    final compact = MediaQuery.sizeOf(context).width < t.breakpointCompact;
    final actionPillHeight = compact ? t.iconButtonSizePhone : t.controlHeight;
    final promptInstruction = isMasked
        ? (micUnavailable
              ? l10n.todayFiveBlindRecallMicUnavailable
              : l10n.todayFiveBlindRecallPromptHint)
        : isBlindActive
        ? null
        : (isListenOnly
              ? l10n.todayFiveListenOnlyHint
              : l10n.todayFiveSpeakingHint);

    final promptCard = DecoratedBox(
      key: const ValueKey<String>('today-five-prompt-frame'),
      position: DecorationPosition.foreground,
      decoration: ShapeDecoration(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(t.radiusCard),
          side: isRecording
              ? BorderSide(color: t.youLine, width: 1.5)
              : BorderSide.none,
        ),
      ),
      child: EnjoyCard(
        color: isListenOnly ? t.originalSoft : t.paper,
        elevated: false,
        child: Padding(
          padding: EdgeInsets.all(t.space20),
          child: AnimatedSwitcher(
            duration: enjoyMotionDuration(context, t.motionFast),
            switchInCurve: EnjoyThemeTokens.ease,
            switchOutCurve: Curves.easeOut,
            layoutBuilder: (currentChild, previousChildren) => Stack(
              alignment: AlignmentDirectional.topStart,
              children: [...previousChildren, ?currentChild],
            ),
            child: KeyedSubtree(
              key: ValueKey<String>(
                '${item.id}-${isMasked ? 'masked' : 'open'}-${isListenOnly ? 'listen' : 'speak'}',
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (promptInstruction != null) ...[
                    Text(
                      promptInstruction,
                      style: tt.bodySmall?.copyWith(color: t.ink3),
                    ),
                    SizedBox(height: t.space12),
                  ],
                  if (isMasked) ...[
                    Text(
                      item.secondaryText ?? '',
                      style: enjoyDisplayStyle(
                        context,
                        size: 22,
                        color: t.ink,
                        height: 1.4,
                      ),
                    ),
                    SizedBox(height: t.space16),
                    TodayFiveBlindRecallMask(targetText: item.text),
                    SizedBox(height: t.space16),
                    TodayFiveBlindRecallHint(
                      item: item,
                      hintUsed: hintUsed,
                      onHint: onHint,
                    ),
                  ] else ...[
                    Text(
                      item.text,
                      style: enjoyDisplayStyle(
                        context,
                        size: 22,
                        color: t.ink,
                        height: 1.4,
                      ),
                    ),
                    if (item.secondaryText case final secondary?) ...[
                      SizedBox(height: t.space12),
                      Text(
                        secondary,
                        style: tt.bodyMedium?.copyWith(color: t.ink2),
                      ),
                    ],
                    if (hasChunk && isBlindActive) ...[
                      SizedBox(height: t.space12),
                      TodayFiveBlindRecallChunkPill(chunk: chunk),
                    ],
                    if (item.sourceLabel case final label?) ...[
                      SizedBox(height: t.space12),
                      Text(label, style: tt.bodySmall?.copyWith(color: t.ink3)),
                    ],
                    if (item.score case final score?) ...[
                      SizedBox(height: t.space12),
                      Text(
                        l10n.todayFivePreviousScore(score.round()),
                        style: tt.bodySmall?.copyWith(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: t.ink2,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                    if (showPlayOriginal ||
                        hasRecordedTake ||
                        canOpenSource) ...[
                      SizedBox(height: t.space16),
                      Wrap(
                        spacing: t.space8,
                        runSpacing: t.space8,
                        children: [
                          if (showPlayOriginal)
                            TodayFivePlayOriginalPill(
                              isLoading: isLoadingOriginal,
                              isPlaying: isPlayingOriginal,
                              onTap: onTogglePlayOriginal!,
                            ),
                          if (hasRecordedTake)
                            ConstrainedBox(
                              constraints: BoxConstraints(
                                minHeight: actionPillHeight,
                              ),
                              child: EnjoyButton.secondary(
                                key: const ValueKey<String>(
                                  'today-five-blind-play-take',
                                ),
                                size: EnjoyButtonSize.medium,
                                icon: isPlayingTake
                                    ? EnjoyIcons.stop
                                    : EnjoyIcons.headphones,
                                onPressed: onTogglePlayTake,
                                child: Text(
                                  isPlayingTake
                                      ? l10n.todayFiveBlindRecallStopTakeAction
                                      : l10n.todayFiveBlindRecallPlayTakeAction,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          if (canOpenSource)
                            ConstrainedBox(
                              constraints: BoxConstraints(
                                minHeight: actionPillHeight,
                              ),
                              child: EnjoyButton.secondary(
                                key: const ValueKey<String>(
                                  'today-five-open-source',
                                ),
                                size: EnjoyButtonSize.medium,
                                icon: item.craftEntryId != null
                                    ? EnjoyIcons.sparkle
                                    : EnjoyIcons.playCircle,
                                onPressed: onOpenSource,
                                child: Text(
                                  item.isSample
                                      ? l10n.todayFiveOpenSample
                                      : item.craftEntryId != null
                                      ? l10n.todayFiveOpenInCraft
                                      : l10n.todayFiveOpenInPlayer,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final scrollablePrompt = constraints.hasBoundedHeight;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Text(
                  l10n.todayFiveStepProgress(stepIndex + 1, totalSteps),
                  style: enjoyMonoStyle(
                    context,
                    size: 12.5,
                    weight: FontWeight.w600,
                    color: t.ink2,
                  ),
                ),
                SizedBox(width: t.space8),
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: ShapeDecoration(
                      color: item.slot == TodayFiveSlotKind.struggle
                          ? t.youSoft
                          : t.brandSoft,
                      shape: const StadiumBorder(),
                    ),
                    child: Text(
                      _slotLabel(l10n, item.slot),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tt.labelSmall?.copyWith(
                        color: item.slot == TodayFiveSlotKind.struggle
                            ? t.youInk
                            : t.brandInk,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                SizedBox(width: t.space8),
                EnjoyIconButton(
                  icon: EnjoyIcons.close,
                  tooltip: MaterialLocalizations.of(context).closeButtonLabel,
                  variant: EnjoyButtonVariant.ghost,
                  onPressed: onClose,
                ),
              ],
            ),
            SizedBox(height: t.space8),
            TodayFiveStepProgressBar(
              stepIndex: stepIndex,
              totalSteps: totalSteps,
            ),
            SizedBox(height: t.space12),
            Row(
              children: [
                Icon(
                  EnjoyIcons.headphones,
                  size: 16,
                  color: isListenOnly ? t.originalInk : t.ink3,
                ),
                SizedBox(width: t.space8),
                Expanded(
                  child: Text(
                    l10n.todayFiveListenOnlyToggle,
                    style: tt.bodySmall?.copyWith(
                      fontSize: 13,
                      color: isListenOnly ? t.originalInk : t.ink2,
                    ),
                  ),
                ),
                Semantics(
                  label: l10n.todayFiveListenOnlyToggle,
                  child: EnjoySwitch(
                    key: const ValueKey<String>('today-five-listen-only'),
                    value: isListenOnly,
                    onChanged: (enabled) => onModeChanged(
                      enabled
                          ? TodayFivePracticeMode.listenOnly
                          : TodayFivePracticeMode.speaking,
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: t.space12),
            if (scrollablePrompt)
              Flexible(child: SingleChildScrollView(child: promptCard))
            else
              promptCard,
            SizedBox(height: t.space16),
            if (isMasked) ...[
              TodayFiveBlindRecallRevealActions(
                isRecording: isRecording,
                recordingElapsed: recordingElapsed,
                onToggleRecord: onToggleRecord,
                onPeek: onPeek,
              ),
              SizedBox(height: t.space12),
              Row(
                children: [
                  EnjoyButton.ghost(
                    key: const ValueKey<String>('today-five-skip'),
                    onPressed: () =>
                        onRecordAndAdvance(TodayFiveOutcome.skipped),
                    child: Text(l10n.todayFiveSkipAction),
                  ),
                ],
              ),
            ] else if (isBlindActive) ...[
              TodayFiveBlindRecallOutcomeBar(
                onRetry: onRetry,
                onRemembered: onRemembered,
              ),
            ] else ...[
              Row(
                children: [
                  Flexible(
                    child: EnjoyButton.ghost(
                      key: const ValueKey<String>('today-five-skip'),
                      onPressed: () =>
                          onRecordAndAdvance(TodayFiveOutcome.skipped),
                      child: Text(
                        l10n.todayFiveSkipAction,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  SizedBox(width: t.space12),
                  Expanded(
                    flex: 2,
                    child: Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: EnjoyButton.brand(
                        key: const ValueKey<String>('today-five-next'),
                        icon: isListenOnly
                            ? EnjoyIcons.headphones
                            : EnjoyIcons.check,
                        onPressed: () => onRecordAndAdvance(
                          isListenOnly
                              ? TodayFiveOutcome.listened
                              : TodayFiveOutcome.completed,
                        ),
                        child: Text(
                          isListenOnly
                              ? l10n.todayFiveMarkListenedAction
                              : l10n.todayFiveMarkDoneAction,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        );
      },
    );
  }
}
