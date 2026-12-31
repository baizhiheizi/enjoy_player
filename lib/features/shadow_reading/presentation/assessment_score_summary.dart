/// Overall score ring, take playback toggle, and per-dimension score bars for
/// [AssessmentResultBody].
library;

import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/assessment_score_indicators.dart';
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    final takeTooltip = !recordingPlayable
        ? l10n.assessmentRecordingUnavailable
        : takePlaying
        ? l10n.assessmentStopMyRecording
        : l10n.assessmentPlayMyRecording;

    final scoreBars = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ScoreBar(
          label: l10n.assessmentAccuracy,
          value: accuracy,
          scheme: scheme,
        ),
        const SizedBox(height: 12),
        ScoreBar(
          label: l10n.assessmentCompleteness,
          value: completeness,
          scheme: scheme,
        ),
        const SizedBox(height: 12),
        ScoreBar(label: l10n.assessmentFluency, value: fluency, scheme: scheme),
        if (prosody != null) ...[
          const SizedBox(height: 12),
          ScoreBar(
            label: l10n.assessmentProsody,
            value: prosody!,
            scheme: scheme,
          ),
        ],
      ],
    );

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
        ),
      ),
    );

    if (layoutCompact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Center(
            child: OverallScoreRing(
              score: overall,
              label: l10n.assessmentOverallScore,
              scheme: scheme,
              tt: tt,
              trailing: takeControl,
            ),
          ),
          const SizedBox(height: 24),
          scoreBars,
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        OverallScoreRing(
          score: overall,
          label: l10n.assessmentOverallScore,
          scheme: scheme,
          tt: tt,
          trailing: takeControl,
        ),
        const SizedBox(width: 24),
        Expanded(child: scoreBars),
      ],
    );
  }
}
