/// Profile Practice statistics card with optional daily goal quick-pick trigger.
library;

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/editorial_header.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:enjoy_player/features/library/domain/learning_statistics.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

const double _kFigureSize = 32;

/// Structured duration segments separating numbers from localized units.
List<({String text, bool isUnit})> profileDurationSegments(
  AppLocalizations l10n,
  int ms,
) {
  final minutes = ms ~/ 60000;
  if (minutes < 60) {
    return [
      (text: '$minutes', isUnit: false),
      (text: ' ${l10n.profileMinutesUnit}', isUnit: true),
    ];
  }
  final h = minutes ~/ 60;
  final m = (minutes % 60).toString().padLeft(2, '0');
  return [
    (text: '$h', isUnit: false),
    (text: l10n.profileHoursUnit, isUnit: true),
    (text: ' $m', isUnit: false),
    (text: l10n.profileShortMinutesUnit, isUnit: true),
  ];
}

class ProfilePracticeCard extends StatelessWidget {
  const ProfilePracticeCard({
    super.key,
    required this.stats,
    this.goalMinutes,
    this.onEditGoal,
  });

  final LearningStatistics? stats;
  final int? goalMinutes;
  final VoidCallback? onEditGoal;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final compact = MediaQuery.sizeOf(context).width < t.breakpointCompact;
    final s = stats;
    final todayMs = s?.today.recordingDurationMs ?? 0;
    final totalMs =
        todayMs +
        (s?.week.recordingDurationMs ?? 0) +
        (s?.month.recordingDurationMs ?? 0);
    final goal = goalMinutes;
    final showGoalProgress = goal != null && goal > 0;
    final progress = showGoalProgress
        ? ((todayMs / 60000) / goal).clamp(0.0, 1.0)
        : 0.0;
    final cells = [
      (l10n.profileStatTodayTitle, s?.today.recordingDurationMs),
      (l10n.profileStatWeekTitle, s?.week.recordingDurationMs),
      (l10n.profileStatMonthTitle, s?.month.recordingDurationMs),
    ];
    final goalLabel = showGoalProgress
        ? l10n.profileDailyGoalBadge(goal)
        : l10n.profileSetDailyGoal;

    return EnjoyCard(
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 18 : 24,
          vertical: compact ? 18 : 22,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(child: EnjoyOverline(l10n.profileSectionPractice)),
                if (onEditGoal != null)
                  EnjoyPressable(
                    key: const ValueKey<String>('profile-daily-goal-trigger'),
                    onTap: onEditGoal,
                    borderRadius: BorderRadius.circular(t.radiusFull),
                    semanticsLabel: goalLabel,
                    child: DecoratedBox(
                      decoration: ShapeDecoration(
                        color: t.brandSoft,
                        shape: const StadiumBorder(),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              goalLabel,
                              style: tt.labelSmall?.copyWith(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: t.brandInk,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                            const SizedBox(width: 2),
                            Icon(
                              EnjoyIcons.chevronRightDirectional,
                              size: 13,
                              color: t.brandInk,
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                else
                  Flexible(
                    child: Text(
                      l10n.profileSyncedFromAccount,
                      maxLines: 1,
                      textAlign: TextAlign.end,
                      overflow: TextOverflow.ellipsis,
                      style: tt.bodySmall?.copyWith(
                        fontSize: 12.5,
                        color: t.ink3,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (i, (label, ms)) in cells.indexed) ...[
                  if (i > 0) const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _ProfileFigure(
                          segments: ms == null
                              ? const [(text: '—', isUnit: false)]
                              : profileDurationSegments(l10n, ms),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          label,
                          style: tt.bodySmall?.copyWith(
                            fontSize: 12.5,
                            color: t.ink3,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
            if (showGoalProgress) ...[
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: SizedBox(
                  height: 6,
                  child: Stack(
                    children: [
                      Positioned.fill(child: ColoredBox(color: t.sunk)),
                      FractionallySizedBox(
                        widthFactor: progress,
                        heightFactor: 1,
                        child: DecoratedBox(
                          key: const ValueKey<String>(
                            'profile-practice-goal-bar',
                          ),
                          decoration: BoxDecoration(
                            gradient: t.logo,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            if (totalMs == 0) ...[
              const SizedBox(height: 14),
              Text(
                l10n.profilePracticeEmptyHint,
                style: tt.bodySmall?.copyWith(fontSize: 12.5, color: t.ink3),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ProfileFigure extends StatelessWidget {
  const _ProfileFigure({required this.segments});

  final List<({String text, bool isUnit})> segments;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final unitStyle = tt.bodyMedium?.copyWith(
      fontSize: 15,
      fontWeight: FontWeight.w400,
      color: t.ink3,
      height: 1,
    );
    final figure = Text.rich(
      TextSpan(
        children: [
          for (final seg in segments)
            TextSpan(text: seg.text, style: seg.isUnit ? unitStyle : null),
        ],
      ),
      maxLines: 1,
      softWrap: false,
      style: enjoyDisplayStyle(
        context,
        size: _kFigureSize,
        color: t.ink,
        height: 1,
      ),
    );
    return SizedBox(
      height: _kFigureSize,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.bottomStart,
        child: figure,
      ),
    );
  }
}
