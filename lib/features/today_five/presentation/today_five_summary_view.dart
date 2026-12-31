/// Completion summary view for Home "Today's 5 minutes" sessions.
library;

import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:enjoy_player/features/today_five/domain/today_five_plan.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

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
        ? l10n.todayFiveDurationMinutesSeconds(
            mins,
            secs.toString().padLeft(2, '0'),
          )
        : l10n.todayFiveDurationSeconds(secs);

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
      radius: t.radiusTile,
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
