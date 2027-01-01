/// Retest prompt, score entry, before/after progression, and Craft save CTA.
library;

import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/presentation/section_label.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_dropdown_field.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_pill_badge.dart';
import 'package:enjoy_player/features/speech_dna/domain/speech_dna_models.dart';
import 'package:enjoy_player/features/speech_dna/presentation/widgets/speech_dna_audio_button.dart';
import 'package:enjoy_player/features/speech_dna/presentation/widgets/speech_dna_score_format.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

const double _kRetestStackBelow = 420;

class SpeechDnaRetestSection extends StatelessWidget {
  const SpeechDnaRetestSection({
    required this.round,
    required this.sentence,
    required this.scoreController,
    required this.scoreError,
    required this.onScoreChanged,
    required this.submittingRetest,
    required this.savingToCraft,
    required this.savedToCraft,
    required this.onCompleteRetest,
    required this.onSaveToCraft,
    super.key,
  });

  final SpeechDnaRound round;
  final String sentence;
  final TextEditingController scoreController;
  final String? scoreError;
  final VoidCallback onScoreChanged;
  final bool submittingRetest;
  final bool savingToCraft;
  final bool savedToCraft;
  final VoidCallback onCompleteRetest;
  final VoidCallback onSaveToCraft;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final delta = round.effectiveDelta;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        SectionLabel(icon: EnjoyIcons.speak, text: l10n.speechDnaRetestHeading),
        if (!round.isCompleted) ...[
          const SizedBox(height: 6),
          Text(
            l10n.speechDnaRetestHint,
            style: tt.bodySmall?.copyWith(color: t.ink2),
          ),
        ],
        const SizedBox(height: 12),
        Text(
          sentence,
          style: enjoyDisplayStyle(
            context,
            size: 20,
            color: t.ink,
            height: 1.35,
          ),
        ),
        if (round.isCompleted) ...[
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    l10n.speechDnaBeforeLabel,
                    style: tt.bodySmall?.copyWith(fontSize: 13, color: t.ink3),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    formatSpeechDnaScore(round.baselineScore),
                    style: enjoyMonoStyle(context, size: 13, color: t.ink2),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Icon(
                      EnjoyIcons.arrowRightDirectional,
                      size: 14,
                      color: t.ink3,
                    ),
                  ),
                  Text(
                    l10n.speechDnaAfterLabel,
                    style: tt.bodySmall?.copyWith(fontSize: 13, color: t.ink3),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    formatSpeechDnaScore(round.retestScore),
                    style: enjoyMonoStyle(
                      context,
                      size: 13,
                      weight: FontWeight.w600,
                      color: t.ink,
                    ),
                  ),
                ],
              ),
              if (delta != null)
                EnjoyPillBadge(
                  label: formatSpeechDnaDelta(delta),
                  emphasized: delta > 0,
                ),
            ],
          ),
          if (round.baselineRecordingUrl != null ||
              round.retestRecordingUrl != null) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                if (round.baselineRecordingUrl case final baselineUrl?)
                  SpeechDnaAudioButton(
                    url: baselineUrl,
                    label: l10n.speechDnaPlayBeforeAction,
                  ),
                if (round.retestRecordingUrl case final retestUrl?)
                  SpeechDnaAudioButton(
                    url: retestUrl,
                    label: l10n.speechDnaPlayAfterAction,
                  ),
              ],
            ),
          ],
        ] else ...[
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              final stacked = constraints.maxWidth < _kRetestStackBelow;
              final inputTheme = Theme.of(context).inputDecorationTheme;
              final scoreField = EnjoyLabeledField(
                label: l10n.speechDnaRetestScoreLabel,
                child: TextField(
                  key: const ValueKey<String>('speech-dna-retest-score'),
                  controller: scoreController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                  ],
                  decoration: InputDecoration(
                    hintText: l10n.speechDnaRetestScoreHint,
                    isDense: true,
                    enabledBorder: scoreError == null
                        ? null
                        : inputTheme.errorBorder,
                    focusedBorder: scoreError == null
                        ? null
                        : inputTheme.focusedErrorBorder,
                  ),
                  onChanged: (_) => onScoreChanged(),
                  onSubmitted: (_) {
                    if (!submittingRetest) onCompleteRetest();
                  },
                ),
              );
              final errorText = scoreError == null
                  ? null
                  : Padding(
                      padding: const EdgeInsetsDirectional.only(
                        top: 6,
                        start: 12,
                      ),
                      child: Text(
                        scoreError!,
                        style:
                            inputTheme.errorStyle ??
                            tt.bodySmall?.copyWith(color: t.danger),
                      ),
                    );
              final submitButton = EnjoyButton.primary(
                key: const ValueKey<String>('speech-dna-complete-retest'),
                expand: stacked,
                onPressed: submittingRetest ? null : onCompleteRetest,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (submittingRetest) ...[
                      const LoadingIcon(size: 16, strokeWidth: 2),
                      const SizedBox(width: 8),
                    ],
                    Flexible(
                      child: Text(
                        l10n.speechDnaRetestFinishAction,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              );
              if (stacked) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    scoreField,
                    ?errorText,
                    SizedBox(height: t.space12),
                    submitButton,
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      SizedBox(width: 164, child: scoreField),
                      const SizedBox(width: 12),
                      Flexible(child: submitButton),
                    ],
                  ),
                  ?errorText,
                ],
              );
            },
          ),
        ],
        const SizedBox(height: 12),
        EnjoyButton.ghost(
          key: const ValueKey<String>('speech-dna-save-to-craft'),
          size: EnjoyButtonSize.small,
          icon: savingToCraft
              ? null
              : (savedToCraft
                    ? EnjoyIcons.checkCircleFill
                    : EnjoyIcons.sparkle),
          onPressed: savingToCraft || savedToCraft ? null : onSaveToCraft,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (savingToCraft) ...[
                const LoadingIcon(size: 14, strokeWidth: 2),
                const SizedBox(width: 6),
              ],
              Text(
                savedToCraft
                    ? l10n.speechDnaSavedToCraft
                    : l10n.speechDnaSaveToCraftAction,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
