part of '../vocabulary_flashcard.dart';

bool _isCjkLanguageTag(String tag) {
  final lower = tag.toLowerCase();
  return lower.startsWith('zh') ||
      lower.startsWith('ja') ||
      lower.startsWith('ko');
}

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
    final tt = Theme.of(context).textTheme;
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
    final uiLocale = Localizations.maybeLocaleOf(context)?.languageCode ?? '';
    final skipItalic =
        _isCjkLanguageTag(localeTag) || _isCjkLanguageTag(uiLocale);
    final contextBase = type.bodyStyle.copyWith(
      fontSize: 15.5,
      height: 1.6,
      fontStyle: skipItalic ? FontStyle.normal : FontStyle.italic,
      color: t.ink2,
    );
    final contextHighlight = contextBase.copyWith(
      fontStyle: skipItalic ? FontStyle.normal : FontStyle.italic,
      fontWeight: FontWeight.w600,
      color: t.ink,
      backgroundColor: t.originalSoft,
    );
    final hint = isDesktop
        ? l10n.vocabularyFlipHintShortcuts
        : l10n.vocabularyFlipHint;
    final narrow = MediaQuery.sizeOf(context).width < t.breakpointCompact;
    final pad = narrow ? t.space16 : t.space24;

    return SizedBox.expand(
      child: EnjoyCard(
        radius: t.radiusCard,
        clip: true,
        child: EnjoyTappableSurface(
          borderRadius: BorderRadius.circular(t.radiusCard),
          enableHoverScale: false,
          semanticsLabel: l10n.vocabularyFlipHint,
          onTap: onFlip,
          child: LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                padding: EdgeInsets.all(pad),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: (constraints.maxHeight - pad * 2).clamp(
                      0.0,
                      double.infinity,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const SizedBox.shrink(),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 440),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              word,
                              textAlign: TextAlign.center,
                              style: enjoyDisplayStyle(
                                context,
                                size: narrow ? 34 : 42,
                                color: t.ink,
                                height: 1.12,
                                letterSpacing: -0.6,
                              ),
                            ),
                            if (ipa.isNotEmpty || pos != null) ...[
                              SizedBox(height: t.space8),
                              Wrap(
                                alignment: WrapAlignment.center,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 6,
                                runSpacing: 4,
                                children: [
                                  if (ipa.isNotEmpty)
                                    Text(
                                      ipa,
                                      textAlign: TextAlign.center,
                                      style: enjoyIpaStyle(
                                        context,
                                        size: 13.5,
                                        color: t.ink3,
                                      ),
                                    ),
                                  if (ipa.isNotEmpty && pos != null)
                                    Text(
                                      '·',
                                      style: tt.bodySmall?.copyWith(
                                        color: t.ink3,
                                      ),
                                    ),
                                  if (pos != null)
                                    Text(
                                      pos,
                                      textAlign: TextAlign.center,
                                      style: tt.bodySmall?.copyWith(
                                        fontSize: 13,
                                        color: t.ink3,
                                      ),
                                    ),
                                ],
                              ),
                            ],
                            SizedBox(height: t.space4),
                            PronounceIconButton(
                              text: word,
                              localeTag: localeTag,
                              surfaceId: PronounceSurfaceId.flashcard,
                              compact: true,
                              label: l10n.vocabularyPronounce,
                            ),
                            if (contextText?.trim().isNotEmpty == true) ...[
                              SizedBox(height: t.space16),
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
                              ),
                            ],
                          ],
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.only(top: t.space16),
                        child: Text(
                          hint,
                          textAlign: TextAlign.center,
                          style: tt.labelSmall?.copyWith(
                            fontSize: 12,
                            color: t.ink3,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
