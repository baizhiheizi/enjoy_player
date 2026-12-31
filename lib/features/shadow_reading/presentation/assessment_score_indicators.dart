/// Score readouts for the assessment result surfaces: the overall progress
/// ring, the tinted level pill, and per-skill linear bars, all colored by the
/// level palettes of `score_level.dart`.
library;

import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_progress_ring.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/score_level.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class OverallScoreRing extends StatelessWidget {
  const OverallScoreRing({
    required this.score,
    required this.label,
    required this.scheme,
    required this.tt,
    this.trailing,
    this.diameter = 112,
    this.showHeaderLabel = true,
    this.showLevelPill = true,
    super.key,
  });

  final int score;
  final String label;
  final ColorScheme scheme;
  final TextTheme tt;
  final Widget? trailing;
  final double diameter;
  final bool showHeaderLabel;
  final bool showLevelPill;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context)!;
    final level = assessmentScoreLevel(score);
    final color = assessmentScoreColor(t, level);
    final trackColor = assessmentScoreBackground(t, level);
    final strokeWidth = diameter <= 92 ? 7.0 : 8.5;
    final numberSize = diameter <= 92 ? 32.0 : 40.0;

    final ring = Semantics(
      label: '$label: $score',
      child: SizedBox(
        width: diameter,
        height: diameter,
        child: Stack(
          alignment: Alignment.center,
          children: [
            SizedBox.expand(
              child: CustomPaint(
                painter: EnjoyProgressRingPainter(
                  progress: (score / 100).clamp(0.0, 1.0),
                  trackColor: trackColor,
                  progressColor: color,
                  strokeWidth: strokeWidth,
                ),
              ),
            ),
            Text(
              '$score',
              style: enjoyDisplayStyle(
                context,
                size: numberSize,
                color: t.ink,
                height: 1,
              ),
            ),
          ],
        ),
      ),
    );

    if (!showHeaderLabel && !showLevelPill && trailing == null) {
      return ring;
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showHeaderLabel) ...[
          Text(
            label.toUpperCase(),
            style: tt.labelSmall?.copyWith(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: enjoyLetterSpacing(context, 0.88),
              color: t.ink3,
            ),
          ),
          const SizedBox(height: 8),
        ],
        ring,
        if (showLevelPill) ...[
          const SizedBox(height: 10),
          AssessmentLevelPill(
            level: level,
            label: assessmentScoreLevelLabel(l10n, level),
          ),
        ],
        if (trailing != null) ...[const SizedBox(height: 10), trailing!],
      ],
    );
  }
}

/// Small tinted pill naming a score level.
class AssessmentLevelPill extends StatelessWidget {
  const AssessmentLevelPill({
    required this.level,
    required this.label,
    super.key,
  });

  final AssessmentScoreLevel level;
  final String label;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final color = assessmentScoreColor(t, level);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: ShapeDecoration(
        color: assessmentScoreBackground(t, level),
        shape: const StadiumBorder(),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class ScoreBar extends StatelessWidget {
  const ScoreBar({
    required this.label,
    required this.value,
    required this.scheme,
    this.compact = false,
    super.key,
  });

  final String label;
  final int value;
  final ColorScheme scheme;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final level = assessmentScoreLevel(value);
    final color = assessmentScoreColor(t, level);
    final fraction = (value / 100).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: tt.bodyMedium?.copyWith(
                  fontSize: compact ? 12.5 : 14,
                  fontWeight: FontWeight.w500,
                  color: t.ink2,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              '$value',
              style: enjoyMonoStyle(
                context,
                size: compact ? 13 : 14,
                weight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
        SizedBox(height: compact ? 4 : 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: SizedBox(
            height: compact ? 5 : 6,
            child: ColoredBox(
              color: assessmentScoreBackground(t, level),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: FractionallySizedBox(
                  widthFactor: fraction,
                  heightFactor: 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
