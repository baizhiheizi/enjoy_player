part of '../vocabulary_flashcard.dart';

enum _FlashcardBackTab { context, dictionary }

class _FlashcardBack extends StatefulWidget {
  const _FlashcardBack({
    required this.item,
    required this.primaryContext,
    required this.localeTag,
    required this.actions,
    required this.fetchState,
    required this.contextState,
    required this.stopPronounce,
  });

  final VocabularyItem item;
  final VocabularyContext? primaryContext;
  final String localeTag;
  final FlashcardActions actions;
  final FlashcardFetchState fetchState;
  final FlashcardContextState contextState;
  final VoidCallback stopPronounce;

  @override
  State<_FlashcardBack> createState() => _FlashcardBackState();
}

class _FlashcardBackState extends State<_FlashcardBack> {
  _FlashcardBackTab _tab = _FlashcardBackTab.context;

  @override
  void didUpdateWidget(covariant _FlashcardBack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.item.id != widget.item.id) {
      _tab = _FlashcardBackTab.context;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final narrow = MediaQuery.sizeOf(context).width < t.breakpointCompact;
    final hPad = narrow ? t.space16 : t.space24;
    final item = widget.item;
    final hasContext = widget.primaryContext?.text.trim().isNotEmpty == true;
    final activeTab = hasContext ? _tab : _FlashcardBackTab.dictionary;
    final dictionary = decodeDictionaryExplanation(item.explanation);
    final ipa = dictionary?.ipa == null
        ? ''
        : formatIpaWithSlashes(dictionary!.ipa!);

    final dictionaryBody = _TabBody(
      horizontalPadding: hPad,
      child: FlashcardDictionaryTab(
        key: ValueKey('dict-${item.id}'),
        explanation: item.explanation,
        fetchInFlight: widget.fetchState.dictionaryFetchInFlight,
        error: widget.fetchState.dictionaryError,
        onFetch: widget.actions.onFetchDictionary,
      ),
    );

    final flipBackButton = EnjoyPressable(
      key: const ValueKey('flashcard-flip-back'),
      onTap: widget.actions.enabled
          ? () {
              widget.stopPronounce();
              widget.actions.onUnflip();
            }
          : null,
      borderRadius: BorderRadius.circular(t.radiusControl),
      semanticsLabel: l10n.vocabularyFlipBack,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: narrow ? t.iconButtonSizePhone : 32,
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: t.space8, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                l10n.vocabularyFlipBack,
                style: tt.labelMedium?.copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: t.ink2,
                ),
              ),
              if (isDesktop) ...[
                const SizedBox(width: 6),
                const EnjoyKeycap(label: 'Space'),
              ],
            ],
          ),
        ),
      ),
    );

    return SizedBox.expand(
      child: EnjoyCard(
        radius: t.radiusCard,
        clip: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsetsDirectional.fromSTEB(
                hPad,
                narrow ? t.space16 : t.space20,
                narrow ? t.space12 : t.space16,
                t.space12,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            Text(
                              item.word,
                              style: enjoyDisplayStyle(
                                context,
                                size: narrow ? 24 : 28,
                                color: t.ink,
                                height: 1.15,
                                letterSpacing: -0.35,
                              ),
                            ),
                            if (ipa.isNotEmpty)
                              Text(
                                ipa,
                                style: enjoyIpaStyle(
                                  context,
                                  size: 13.5,
                                  color: t.ink3,
                                ),
                              ),
                          ],
                        ),
                      ),
                      PronounceIconButton(
                        text: item.word,
                        localeTag: widget.localeTag,
                        surfaceId: PronounceSurfaceId.flashcard,
                        compact: true,
                      ),
                      if (!narrow) flipBackButton,
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      _FlashcardStatusPill(status: item.status),
                      if (narrow) flipBackButton,
                    ],
                  ),
                ],
              ),
            ),
            if (hasContext) ...[
              Padding(
                padding: EdgeInsets.fromLTRB(hPad, 0, hPad, t.space12),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: EnjoySegmentedControl<_FlashcardBackTab>(
                    compact: true,
                    value: activeTab,
                    onChanged: (next) => setState(() => _tab = next),
                    segments: [
                      EnjoySegment(
                        value: _FlashcardBackTab.context,
                        label: l10n.vocabularyContext,
                      ),
                      EnjoySegment(
                        value: _FlashcardBackTab.dictionary,
                        label: l10n.vocabularyDictionary,
                      ),
                    ],
                  ),
                ),
              ),
            ],
            Divider(height: 1, thickness: 1, color: t.line),
            Expanded(
              child: ScrollbarTheme(
                data: ScrollbarThemeData(
                  thickness: WidgetStateProperty.all(4),
                  radius: Radius.circular(t.radiusFull),
                  thumbColor: WidgetStateProperty.all(
                    t.ink3.withValues(alpha: 0.35),
                  ),
                ),
                child: activeTab == _FlashcardBackTab.dictionary
                    ? dictionaryBody
                    : _TabBody(
                        horizontalPadding: hPad,
                        child: FlashcardContextTab(
                          word: item.word,
                          primaryContext: widget.primaryContext,
                          actions: widget.actions,
                          fetchState: widget.fetchState,
                          contextState: widget.contextState,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FlashcardStatusPill extends StatelessWidget {
  const _FlashcardStatusPill({required this.status});

  final VocabularyStatus status;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context)!;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: ShapeDecoration(color: t.sunk, shape: const StadiumBorder()),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: vocabularyStatusColor(t, status),
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            vocabularyStatusLabel(l10n, status),
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: t.ink2,
            ),
          ),
        ],
      ),
    );
  }
}

class _TabBody extends StatefulWidget {
  const _TabBody({required this.horizontalPadding, required this.child});

  final double horizontalPadding;
  final Widget child;

  @override
  State<_TabBody> createState() => _TabBodyState();
}

class _TabBodyState extends State<_TabBody> {
  final _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    return Scrollbar(
      controller: _scrollController,
      child: SingleChildScrollView(
        controller: _scrollController,
        padding: EdgeInsets.fromLTRB(
          widget.horizontalPadding,
          t.space16,
          widget.horizontalPadding,
          t.space20,
        ),
        child: widget.child,
      ),
    );
  }
}
