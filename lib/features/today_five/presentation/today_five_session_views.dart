/// Step and completion summary views for Home "Today's 5 minutes" sessions.
library;

import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_switch.dart';
import 'package:enjoy_player/features/today_five/domain/today_five_plan.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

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
    final canOpenSource =
        item.isSample || item.mediaId != null || item.craftEntryId != null;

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
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: ShapeDecoration(
                color: item.slot == TodayFiveSlotKind.struggle
                    ? t.youSoft
                    : t.brandSoft,
                shape: const StadiumBorder(),
              ),
              child: Text(
                _slotLabel(l10n, item.slot),
                style: tt.labelSmall?.copyWith(
                  color: item.slot == TodayFiveSlotKind.struggle
                      ? t.youInk
                      : t.brandInk,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const Spacer(),
            EnjoyIconButton(
              icon: EnjoyIcons.close,
              tooltip: MaterialLocalizations.of(context).closeButtonLabel,
              variant: EnjoyButtonVariant.ghost,
              size: 36,
              onPressed: onClose,
            ),
          ],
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
        EnjoyCard(
          color: isListenOnly ? t.originalSoft : t.paper,
          elevated: false,
          child: Padding(
            padding: EdgeInsets.all(t.space20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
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
                if (item.sourceLabel case final label?) ...[
                  SizedBox(height: t.space12),
                  Text(label, style: tt.bodySmall?.copyWith(color: t.ink3)),
                ],
                if (item.score case final score?) ...[
                  SizedBox(height: t.space12),
                  Text(
                    l10n.todayFivePreviousScore(score.round()),
                    style: enjoyMonoStyle(
                      context,
                      size: 12.5,
                      weight: FontWeight.w600,
                      color: t.ink2,
                    ),
                  ),
                ],
                if (canOpenSource) ...[
                  SizedBox(height: t.space16),
                  EnjoyButton.secondary(
                    key: const ValueKey<String>('today-five-open-source'),
                    size: EnjoyButtonSize.small,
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
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        SizedBox(height: t.space16),
        Text(
          isListenOnly
              ? l10n.todayFiveListenOnlyHint
              : l10n.todayFiveSpeakingHint,
          style: tt.bodySmall?.copyWith(color: t.ink3),
        ),
        SizedBox(height: t.space16),
        Row(
          children: [
            EnjoyButton.ghost(
              key: const ValueKey<String>('today-five-skip'),
              onPressed: () => onRecordAndAdvance(TodayFiveOutcome.skipped),
              child: Text(l10n.todayFiveSkipAction),
            ),
            const Spacer(),
            EnjoyButton.brand(
              key: const ValueKey<String>('today-five-next'),
              icon: isListenOnly ? EnjoyIcons.headphones : EnjoyIcons.check,
              onPressed: () => onRecordAndAdvance(
                isListenOnly
                    ? TodayFiveOutcome.listened
                    : TodayFiveOutcome.completed,
              ),
              child: Text(
                isListenOnly
                    ? l10n.todayFiveMarkListenedAction
                    : l10n.todayFiveMarkDoneAction,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class TodayFiveSummaryView extends StatelessWidget {
  const TodayFiveSummaryView({
    required this.summary,
    required this.onDone,
    super.key,
  });

  final TodayFiveSummary summary;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final mins = summary.elapsedSeconds ~/ 60;
    final secs = summary.elapsedSeconds % 60;
    final elapsedText = mins > 0
        ? '${mins}m ${secs.toString().padLeft(2, '0')}s'
        : '${secs}s';

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: t.brandSoft,
              shape: BoxShape.circle,
            ),
            child: Icon(
              EnjoyIcons.checkCircleFill,
              size: 28,
              color: t.brandInk,
            ),
          ),
        ),
        SizedBox(height: t.space12),
        Text(
          l10n.todayFiveSummaryTitle,
          textAlign: TextAlign.center,
          style: enjoyDisplayStyle(context, size: 24, color: t.ink),
        ),
        SizedBox(height: t.space8),
        Text(
          l10n.todayFiveSummarySubtitle(elapsedText),
          textAlign: TextAlign.center,
          style: tt.bodySmall?.copyWith(color: t.ink2),
        ),
        SizedBox(height: t.space20),
        Row(
          children: [
            Expanded(
              child: _SummaryMetric(
                label: l10n.todayFiveSummaryPracticed,
                value: summary.completedCount,
              ),
            ),
            SizedBox(width: t.space8),
            Expanded(
              child: _SummaryMetric(
                label: l10n.todayFiveSummaryListened,
                value: summary.listenedCount,
              ),
            ),
            SizedBox(width: t.space8),
            Expanded(
              child: _SummaryMetric(
                label: l10n.todayFiveSummarySkipped,
                value: summary.skippedCount,
              ),
            ),
          ],
        ),
        SizedBox(height: t.space20),
        EnjoyButton.brand(
          key: const ValueKey<String>('today-five-summary-done'),
          expand: true,
          onPressed: onDone,
          child: Text(l10n.todayFiveSummaryDoneAction),
        ),
      ],
    );
  }
}

class _SummaryMetric extends StatelessWidget {
  const _SummaryMetric({required this.label, required this.value});

  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    return EnjoyCard(
      elevated: false,
      color: t.sunk,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: t.space12,
          vertical: t.space12,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '$value',
              style: enjoyDisplayStyle(context, size: 24, color: t.ink),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: tt.bodySmall?.copyWith(color: t.ink2),
            ),
          ],
        ),
      ),
    );
  }
}
