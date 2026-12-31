/// Overall score ring, take playback toggle, re-assess action, and per-dimension
/// score bars for [AssessmentResultBody].
library;

import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/assessment_score_indicators.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/score_level.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class AssessmentScoreSummary extends StatelessWidget {
  const AssessmentScoreSummary({
    required this.overall,
    required this.accuracy,
    required this.completeness,
    required this.fluency,
    required this.prosody,
    required this.layoutCompact,
    required this.recordingPlayable,
    required this.takePlaying,
    required this.onToggleFullTake,
    this.onReassess,
    super.key,
  });

  final int overall;
  final int accuracy;
  final int completeness;
  final int fluency;
  final int? prosody;
  final bool layoutCompact;
  final bool recordingPlayable;
  final bool takePlaying;
  final VoidCallback onToggleFullTake;
  final VoidCallback? onReassess;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final level = assessmentScoreLevel(overall);

    final takeTooltip = !recordingPlayable
        ? l10n.assessmentRecordingUnavailable
        : takePlaying
        ? l10n.assessmentStopMyRecording
        : l10n.assessmentPlayMyRecording;

    final takeControl = Tooltip(
      message: takeTooltip,
      child: EnjoyButton.secondary(
        size: EnjoyButtonSize.small,
        icon: takePlaying ? EnjoyIcons.stop : EnjoyIcons.play,
        onPressed: recordingPlayable ? onToggleFullTake : null,
        child: Text(
          takePlaying
              ? l10n.assessmentStopMyRecording
              : l10n.assessmentPlayMyRecording,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );

    final reassessControl = onReassess == null
        ? null
        : EnjoyButton.ghost(
            key: const ValueKey('assessment-reassess-button'),
            size: EnjoyButtonSize.small,
            icon: EnjoyIcons.refresh,
            onPressed: onReassess,
            child: Text(
              l10n.assessmentReassess,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          );

    if (layoutCompact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              OverallScoreRing(
                score: overall,
                label: l10n.assessmentOverallScore,
                scheme: scheme,
                tt: tt,
                diameter: 88,
                showHeaderLabel: false,
                showLevelPill: false,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AssessmentLevelPill(
                      level: level,
                      label: assessmentScoreLevelLabel(l10n, level),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [takeControl, ?reassessControl],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: ScoreBar(
                  label: l10n.assessmentAccuracy,
                  value: accuracy,
                  scheme: scheme,
                  compact: true,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ScoreBar(
                  label: l10n.assessmentFluency,
                  value: fluency,
                  scheme: scheme,
                  compact: true,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: ScoreBar(
                  label: l10n.assessmentCompleteness,
                  value: completeness,
                  scheme: scheme,
                  compact: true,
                ),
              ),
              if (prosody != null) ...[
                const SizedBox(width: 12),
                Expanded(
                  child: ScoreBar(
                    label: l10n.assessmentProsody,
                    value: prosody!,
                    scheme: scheme,
                    compact: true,
                  ),
                ),
              ] else
                const Expanded(child: SizedBox.shrink()),
            ],
          ),
        ],
      );
    }

    final scoreBars = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ScoreBar(
          label: l10n.assessmentAccuracy,
          value: accuracy,
          scheme: scheme,
        ),
        const SizedBox(height: 10),
        ScoreBar(
          label: l10n.assessmentCompleteness,
          value: completeness,
          scheme: scheme,
        ),
        const SizedBox(height: 10),
        ScoreBar(label: l10n.assessmentFluency, value: fluency, scheme: scheme),
        if (prosody != null) ...[
          const SizedBox(height: 10),
          ScoreBar(
            label: l10n.assessmentProsody,
            value: prosody!,
            scheme: scheme,
          ),
        ],
      ],
    );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        OverallScoreRing(
          score: overall,
          label: l10n.assessmentOverallScore,
          scheme: scheme,
          tt: tt,
          diameter: 104,
          trailing: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              takeControl,
              if (reassessControl != null) ...[
                const SizedBox(height: 6),
                reassessControl,
              ],
            ],
          ),
        ),
        const SizedBox(width: 24),
        Expanded(child: scoreBars),
      ],
    );
  }
}
