/// Current focus phoneme overview card with weak-word audio replay.
library;

import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/presentation/section_label.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/editorial_header.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_pill_badge.dart';
import 'package:enjoy_player/features/speech_dna/domain/speech_dna_models.dart';
import 'package:enjoy_player/features/speech_dna/presentation/widgets/speech_dna_audio_button.dart';
import 'package:enjoy_player/features/speech_dna/presentation/widgets/speech_dna_score_format.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

const double _kFocusCtaExpandBelow = 440;

class SpeechDnaFocusCard extends StatelessWidget {
  const SpeechDnaFocusCard({
    required this.focus,
    required this.canStartRound,
    required this.startingRound,
    required this.startLabel,
    required this.onStartRound,
    super.key,
  });

  final SpeechDnaFocus focus;
  final bool canStartRound;
  final bool startingRound;
  final String startLabel;
  final VoidCallback onStartRound;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < t.breakpointCompact;
        final expandCta = constraints.maxWidth < _kFocusCtaExpandBelow;

        return EnjoyCard(
          key: const ValueKey<String>('speech-dna-focus-card'),
          child: Padding(
            padding: EdgeInsets.all(compact ? t.space16 : 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: EnjoyOverline(
                        l10n.speechDnaFocusOverline,
                        color: t.originalInk,
                      ),
                    ),
                    if (focus.sampleCount > 0)
                      Text(
                        l10n.speechDnaFocusSamples(focus.sampleCount),
                        style: tt.labelSmall?.copyWith(
                          fontSize: 12,
                          color: t.ink3,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      formatSpeechDnaPhoneme(focus.phoneme),
                      style: enjoyIpaStyle(
                        context,
                        size: 32,
                        weight: FontWeight.w600,
                        color: t.ink,
                        height: 1.1,
                      ),
                    ),
                    if (focus.ewmaScore != null)
                      EnjoyPillBadge(
                        label: l10n.speechDnaEwmaScore(
                          formatSpeechDnaScore(focus.ewmaScore),
                        ),
                      ),
                  ],
                ),
                if (focus.ipaHint case final hint?) ...[
                  const SizedBox(height: 8),
                  Text(hint, style: tt.bodyMedium?.copyWith(color: t.ink2)),
                ],
                if (focus.weakWords.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  SectionLabel(
                    icon: EnjoyIcons.speak,
                    text: l10n.speechDnaWeakWordsHeading,
                  ),
                  const SizedBox(height: 10),
                  for (var i = 0; i < focus.weakWords.length; i++) ...[
                    if (i > 0) Divider(height: 1, thickness: 1, color: t.line),
                    _WeakWordRow(word: focus.weakWords[i]),
                  ],
                ],
                if (canStartRound) ...[
                  const SizedBox(height: 20),
                  EnjoyButton.brand(
                    key: const ValueKey<String>('speech-dna-start-round'),
                    expand: expandCta,
                    icon: startingRound ? null : EnjoyIcons.play,
                    onPressed: startingRound ? null : onStartRound,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (startingRound) ...[
                          const LoadingIcon(size: 16, strokeWidth: 2),
                          const SizedBox(width: 8),
                        ],
                        Flexible(
                          child: Text(
                            startLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _WeakWordRow extends StatelessWidget {
  const _WeakWordRow({required this.word});

  final SpeechDnaWeakWord word;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(word.word, style: tt.titleSmall?.copyWith(color: t.ink)),
                if (word.ipa case final ipa?)
                  Text(
                    ipa,
                    style: enjoyIpaStyle(context, size: 12.5, color: t.ink3),
                  ),
              ],
            ),
          ),
          if (word.score != null) ...[
            Text(
              formatSpeechDnaScore(word.score),
              style: enjoyMonoStyle(
                context,
                size: 13,
                weight: FontWeight.w600,
                color: t.ink2,
              ),
            ),
            const SizedBox(width: 8),
          ],
          if (word.recordingUrl case final url?)
            SpeechDnaAudioButton(url: url, compact: true),
        ],
      ),
    );
  }
}
