/// Chronological Before/After history list with baseline/retest audio replay.
library;

import 'package:enjoy_player/core/presentation/section_label.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_pill_badge.dart';
import 'package:enjoy_player/features/speech_dna/domain/speech_dna_models.dart';
import 'package:enjoy_player/features/speech_dna/presentation/widgets/speech_dna_audio_button.dart';
import 'package:enjoy_player/features/speech_dna/presentation/widgets/speech_dna_score_format.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class SpeechDnaHistorySection extends StatelessWidget {
  const SpeechDnaHistorySection({required this.history, super.key});

  final List<SpeechDnaRound> history;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        SectionLabel(
          icon: EnjoyIcons.history,
          text: l10n.speechDnaHistoryHeading,
        ),
        const SizedBox(height: 12),
        if (history.isEmpty)
          EnjoyCard(
            elevated: false,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                l10n.speechDnaHistoryEmpty,
                style: tt.bodyMedium?.copyWith(color: t.ink3),
              ),
            ),
          )
        else
          EnjoyCard(
            padding: EdgeInsets.zero,
            clip: true,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < history.length; i++) ...[
                  if (i > 0) Divider(height: 1, thickness: 1, color: t.line),
                  _HistoryRow(round: history[i]),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.round});

  final SpeechDnaRound round;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final compact = MediaQuery.sizeOf(context).width < t.breakpointCompact;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final delta = round.effectiveDelta;
    final dateText = formatSpeechDnaDate(round.completedAt, locale);

    return Padding(
      key: ValueKey<String>('speech-dna-history-${round.id}'),
      padding: EdgeInsets.symmetric(
        horizontal: compact ? t.space16 : t.space20,
        vertical: t.space16,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Wrap(
                  spacing: 10,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      formatSpeechDnaPhoneme(round.targetPhoneme),
                      style: enjoyIpaStyle(
                        context,
                        size: 19,
                        weight: FontWeight.w600,
                        color: t.ink,
                      ),
                    ),
                    if (dateText.isNotEmpty)
                      Text(
                        dateText,
                        style: tt.bodySmall?.copyWith(color: t.ink3),
                      ),
                  ],
                ),
              ),
              if (delta != null) ...[
                SizedBox(width: t.space8),
                EnjoyPillBadge(
                  label: formatSpeechDnaDelta(delta),
                  emphasized: delta > 0,
                ),
              ],
            ],
          ),
          if (round.retestSentence case final sentence?) ...[
            const SizedBox(height: 6),
            Text(sentence, style: tt.bodyMedium?.copyWith(color: t.ink2)),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _ScoreProgression(
                beforeLabel: l10n.speechDnaBeforeLabel,
                beforeScore: formatSpeechDnaScore(round.baselineScore),
                afterLabel: l10n.speechDnaAfterLabel,
                afterScore: formatSpeechDnaScore(round.retestScore),
              ),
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
      ),
    );
  }
}

class _ScoreProgression extends StatelessWidget {
  const _ScoreProgression({
    required this.beforeLabel,
    required this.beforeScore,
    required this.afterLabel,
    required this.afterScore,
  });

  final String beforeLabel;
  final String beforeScore;
  final String afterLabel;
  final String afterScore;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final labelStyle = tt.bodySmall?.copyWith(fontSize: 12.5, color: t.ink3);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(beforeLabel, style: labelStyle),
        const SizedBox(width: 4),
        Text(
          beforeScore,
          style: enjoyMonoStyle(context, size: 12.5, color: t.ink2),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Icon(
            EnjoyIcons.arrowRightDirectional,
            size: 14,
            color: t.ink3,
          ),
        ),
        Text(afterLabel, style: labelStyle),
        const SizedBox(width: 4),
        Text(
          afterScore,
          style: enjoyMonoStyle(
            context,
            size: 12.5,
            weight: FontWeight.w600,
            color: t.ink,
          ),
        ),
      ],
    );
  }
}
