/// Assessment score and metrics strips for a Craft entry card.
library;

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/score_level.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class CraftScoreFourBarMeter extends StatelessWidget {
  const CraftScoreFourBarMeter({required this.score, super.key});

  final double score;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final filledBars = score <= 0 ? 0 : 4 - assessmentScoreLevel(score).index;
    const heights = [4.0, 6.0, 8.0, 10.0];
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (var i = 0; i < 4; i++)
          Container(
            width: 2.5,
            height: heights[i],
            margin: EdgeInsetsDirectional.only(end: i == 3 ? 0 : 1.5),
            decoration: BoxDecoration(
              color: i < filledBars ? t.ink : t.line,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
      ],
    );
  }
}

class CraftRetryAssessmentStrip extends StatelessWidget {
  const CraftRetryAssessmentStrip({
    required this.isAssessing,
    required this.isDisabled,
    required this.label,
    required this.tooltip,
    required this.onTap,
    super.key,
  });

  final bool isAssessing;
  final bool isDisabled;
  final String label;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    return Tooltip(
      message: tooltip,
      child: EnjoyPressable(
        onTap: isDisabled ? null : onTap,
        borderRadius: BorderRadius.circular(t.radiusControl),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: ShapeDecoration(
            color: t.ground,
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(t.radiusControl),
              side: BorderSide(color: t.line),
            ),
          ),
          child: Row(
            children: [
              if (isAssessing)
                LoadingIcon(size: 14, color: t.brandInk)
              else
                Icon(EnjoyIcons.sparkleFill, size: 14, color: t.brandInk),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: t.brandInk,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                EnjoyIcons.chevronRightDirectional,
                size: 12,
                color: t.brandInk,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class CraftInlineAzureMetricsStrip extends StatelessWidget {
  const CraftInlineAzureMetricsStrip({
    required this.accuracy,
    required this.completeness,
    required this.fluency,
    required this.onOpenReport,
    this.prosody,
    this.compact = false,
    super.key,
  });

  final int accuracy;
  final int completeness;
  final int fluency;
  final int? prosody;
  final bool compact;
  final VoidCallback onOpenReport;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context)!;

    Widget metric(String label, int value) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall
              ?.copyWith(color: t.ink3),
        ),
        const SizedBox(width: 3),
        Text(
          '$value',
          style: enjoyMonoStyle(
            context,
            size: 11.5,
            weight: FontWeight.w600,
            color: t.ink,
          ),
        ),
      ],
    );

    final reportTrigger = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          l10n.craftFullReportAction,
          style: Theme.of(context).textTheme.labelSmall
              ?.copyWith(color: t.brandInk, fontWeight: FontWeight.w600),
        ),
        const SizedBox(width: 2),
        Icon(EnjoyIcons.chevronRightDirectional, size: 12, color: t.brandInk),
      ],
    );

    return EnjoyPressable(
      onTap: onOpenReport,
      borderRadius: BorderRadius.circular(t.radiusControl),
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: 10,
          vertical: compact ? 6 : 8,
        ),
        decoration: ShapeDecoration(
          color: compact ? t.sunk : t.ground,
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(t.radiusControl),
            side: compact ? BorderSide.none : BorderSide(color: t.line),
          ),
        ),
        child: compact
            ? SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        metric(l10n.craftShortAccuracy, accuracy),
                        metric(l10n.craftShortCompleteness, completeness),
                        metric(l10n.craftShortFluency, fluency),
                        if (prosody != null)
                          metric(l10n.craftShortProsody, prosody!),
                      ],
                    ),
                    reportTrigger,
                  ],
                ),
              )
            : Row(
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 10,
                      runSpacing: 4,
                      children: [
                        metric(l10n.craftShortAccuracy, accuracy),
                        metric(l10n.craftShortCompleteness, completeness),
                        metric(l10n.craftShortFluency, fluency),
                        if (prosody != null)
                          metric(l10n.craftShortProsody, prosody!),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  reportTrigger,
                ],
              ),
      ),
    );
  }
}
