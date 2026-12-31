/// The per-word assessment chip row presentation: the color legend for the
/// four chip states and the tappable [WordChip] with score coloring, error
/// text decoration, and karaoke current-word highlight.
library;

import 'package:azure_speech/azure_speech.dart';
import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/score_level.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Key for the word chip cues: score tiers plus omission, insertion, and
/// wavy mispronunciation markers.
class AssessmentWordLegend extends StatelessWidget {
  const AssessmentWordLegend({super.key});

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context)!;
    final style = Theme.of(context).textTheme.labelSmall
        ?.copyWith(fontSize: 11.5, color: t.ink3);

    Widget dotEntry(Color color, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(label, style: style),
      ],
    );

    Widget styledEntry({
      required String label,
      required Color color,
      required TextDecoration decoration,
      TextDecorationStyle? decorationStyle,
    }) => Text(
      label,
      style: style?.copyWith(
        color: color,
        decoration: decoration,
        decorationStyle: decorationStyle,
        decorationColor: color,
      ),
    );

    return Wrap(
      spacing: 12,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        dotEntry(t.scoreGood, l10n.assessmentLevelGood),
        dotEntry(t.scoreWarn, l10n.assessmentLevelFair),
        dotEntry(t.scoreBad, l10n.assessmentLevelPoor),
        styledEntry(
          label: l10n.assessmentErrorTypeOmission,
          color: t.ink3,
          decoration: TextDecoration.lineThrough,
        ),
        styledEntry(
          label: l10n.assessmentErrorTypeInsertion,
          color: t.scoreBad,
          decoration: TextDecoration.lineThrough,
        ),
        styledEntry(
          label: l10n.assessmentErrorTypeMispronunciation,
          color: t.scoreWarn,
          decoration: TextDecoration.underline,
          decorationStyle: TextDecorationStyle.wavy,
        ),
      ],
    );
  }
}

class WordChip extends StatelessWidget {
  const WordChip({
    required this.word,
    required this.selected,
    required this.karaokeCurrent,
    required this.scheme,
    required this.onTap,
    super.key,
  });

  final AzureWordAssessment word;
  final bool selected;
  final bool karaokeCurrent;
  final ColorScheme scheme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final pa = word.pronunciationAssessment;
    final err = pa.errorType;
    final omitted = err == 'Omission';
    final level = assessmentScoreLevel(pa.accuracyScore);
    final fg = karaokeCurrent
        ? t.originalInk
        : omitted
        ? t.ink3
        : assessmentScoreColor(t, level);
    final bg = karaokeCurrent
        ? t.originalSoft
        : omitted
        ? t.sunk
        : assessmentScoreBackground(t, level);

    return EnjoyPressable(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: AnimatedContainer(
        duration: t.motionFast,
        padding: const EdgeInsetsDirectional.fromSTEB(10, 6, 8, 6),
        decoration: ShapeDecoration(
          color: bg,
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(
              color: selected ? fg : Colors.transparent,
              width: 1.5,
            ),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              word.word,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
                color: omitted ? t.ink3 : t.ink,
                decoration: switch (err) {
                  'Insertion' || 'Omission' => TextDecoration.lineThrough,
                  'Mispronunciation' => TextDecoration.underline,
                  _ => null,
                },
                decorationStyle: err == 'Mispronunciation'
                    ? TextDecorationStyle.wavy
                    : null,
                decorationColor: fg,
              ),
            ),
            if (!omitted) ...[
              const SizedBox(width: 6),
              Text(
                '${pa.accuracyScore.round()}',
                style: enjoyMonoStyle(
                  context,
                  size: 11.5,
                  weight: FontWeight.w600,
                  color: fg,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
