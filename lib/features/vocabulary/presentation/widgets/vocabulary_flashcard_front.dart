part of '../vocabulary_flashcard.dart';

class _FlashcardFront extends StatelessWidget {
  const _FlashcardFront({
    required this.word,
    required this.localeTag,
    required this.explanation,
    required this.contextText,
    required this.onFlip,
  });

  final String word;
  final String localeTag;
  final String? explanation;
  final String? contextText;
  final VoidCallback onFlip;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final cs = Theme.of(context).colorScheme;
    final type = TranscriptTypographyTokens.of(context);
    final dictionary = decodeDictionaryExplanation(explanation);
    final ipa = dictionary?.ipa == null
        ? ''
        : formatIpaWithSlashes(dictionary!.ipa!);
    final pos = dictionary?.senses
        .map((s) => s.partOfSpeech?.trim())
        .whereType<String>()
        .where((s) => s.isNotEmpty)
        .firstOrNull;
    final metaParts = <String>[if (ipa.isNotEmpty) ipa, if (pos != null) pos];
    final contextBase = type.bodyStyle.copyWith(
      fontSize: 15.5,
      height: 1.6,
      fontStyle: FontStyle.italic,
      color: cs.onSurfaceVariant,
    );
    final contextHighlight = contextBase.copyWith(
      fontStyle: FontStyle.italic,
      fontWeight: FontWeight.w700,
      color: cs.onSurface,
      backgroundColor: t.brandSoft,
    );
    final hint = isDesktop
        ? l10n.vocabularyFlipHintShortcuts
        : l10n.vocabularyFlipHint;

    return SizedBox.expand(
      child: EnjoyCard(
        child: EnjoyTappableSurface(
          borderRadius: BorderRadius.circular(t.radiusLg),
          semanticsLabel: l10n.vocabularyFlipHint,
          onTap: onFlip,
          child: Padding(
            padding: EdgeInsets.all(t.space24),
            child: Column(
              children: [
                const Spacer(),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        word,
                        textAlign: TextAlign.center,
                        style: type.displaySerifStyle.copyWith(
                          fontSize: 40,
                          fontWeight: FontWeight.w500,
                          height: 1.1,
                          letterSpacing: -0.6,
                          color: cs.onSurface,
                        ),
                      ),
                      if (metaParts.isNotEmpty) ...[
                        SizedBox(height: t.space8),
                        Text(
                          metaParts.join(' · '),
                          textAlign: TextAlign.center,
                          style: type.monoStyle.copyWith(
                            fontSize: 12.5,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ],
                      PronounceIconButton(
                        text: word,
                        localeTag: localeTag,
                        surfaceId: PronounceSurfaceId.flashcard,
                        compact: true,
                        label: l10n.vocabularyPronounce,
                      ),
                      SizedBox(height: t.space16),
                      if (contextText != null && contextText!.isNotEmpty)
                        Text.rich(
                          TextSpan(
                            children: highlightVocabularyWord(
                              text: contextText!,
                              word: word,
                              base: contextBase,
                              highlight: contextHighlight,
                            ),
                          ),
                          textAlign: TextAlign.center,
                          maxLines: 4,
                          overflow: TextOverflow.ellipsis,
                        )
                      else
                        Text(
                          l10n.vocabularyNoContextAvailable,
                          textAlign: TextAlign.center,
                          style: contextBase,
                        ),
                    ],
                  ),
                ),
                const Spacer(),
                Text(
                  hint,
                  textAlign: TextAlign.center,
                  style: type.monoStyle.copyWith(
                    fontSize: 11.5,
                    color: cs.onSurfaceVariant.withValues(alpha: 0.55),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
