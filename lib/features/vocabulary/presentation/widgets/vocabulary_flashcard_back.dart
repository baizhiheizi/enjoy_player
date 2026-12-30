part of '../vocabulary_flashcard.dart';

class _FlashcardBack extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final cs = Theme.of(context).colorScheme;
    final type = TranscriptTypographyTokens.of(context);

    final hasContext = primaryContext?.text.trim().isNotEmpty == true;
    final dictionary = _TabBody(
      child: FlashcardDictionaryTab(
        key: ValueKey('dict-${item.id}'),
        explanation: item.explanation,
        fetchInFlight: fetchState.dictionaryFetchInFlight,
        error: fetchState.dictionaryError,
        onFetch: actions.onFetchDictionary,
      ),
    );
    return SizedBox.expand(
      child: EnjoyCard(
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: actions.enabled
              ? () {
                  stopPronounce();
                  actions.onUnflip();
                }
              : null,
          child: DefaultTabController(
            length: hasContext ? 2 : 1,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: EdgeInsetsDirectional.fromSTEB(
                    t.space24,
                    t.space20,
                    t.space16,
                    0,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          item.word,
                          style: type.displaySerifStyle.copyWith(
                            fontSize: 22,
                            fontWeight: FontWeight.w500,
                            letterSpacing: -0.3,
                            height: 1.15,
                            color: cs.onSurface,
                          ),
                        ),
                      ),
                      PronounceIconButton(
                        text: item.word,
                        localeTag: localeTag,
                        surfaceId: PronounceSurfaceId.flashcard,
                        compact: true,
                      ),
                    ],
                  ),
                ),
                SizedBox(height: t.space12),
                if (hasContext)
                  Align(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: enjoySegmentTrackColor(context),
                        border: Border.all(color: t.line),
                        borderRadius: BorderRadius.circular(t.radiusFull),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(3),
                        child: TabBar(
                          isScrollable: true,
                          tabAlignment: TabAlignment.center,
                          dividerColor: Colors.transparent,
                          indicatorSize: TabBarIndicatorSize.tab,
                          indicator: enjoySegmentThumbDecoration(
                            context,
                            radius: t.radiusFull,
                          ),
                          labelColor: cs.onSurface,
                          unselectedLabelColor: cs.onSurfaceVariant,
                          labelStyle: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(fontWeight: FontWeight.w600),
                          unselectedLabelStyle: Theme.of(context)
                              .textTheme
                              .labelSmall,
                          labelPadding: EdgeInsets.symmetric(
                            horizontal: t.space12,
                          ),
                          overlayColor: const WidgetStatePropertyAll(
                            Colors.transparent,
                          ),
                          splashFactory: NoSplash.splashFactory,
                          tabs: [
                            Tab(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  minHeight: 28,
                                ),
                                child: Center(
                                  widthFactor: 1,
                                  child: Text(l10n.vocabularyContext),
                                ),
                              ),
                            ),
                            Tab(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  minHeight: 28,
                                ),
                                child: Center(
                                  widthFactor: 1,
                                  child: Text(l10n.vocabularyDictionary),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                Expanded(
                  child: ScrollbarTheme(
                    data: ScrollbarThemeData(
                      thickness: WidgetStateProperty.all(4),
                      radius: Radius.circular(t.radiusFull),
                      thumbColor: WidgetStateProperty.all(
                        cs.onSurfaceVariant.withValues(alpha: 0.35),
                      ),
                    ),
                    child: !hasContext
                        ? dictionary
                        : TabBarView(
                            children: [
                              _TabBody(
                                child: FlashcardContextTab(
                                  word: item.word,
                                  primaryContext: primaryContext,
                                  actions: actions,
                                  fetchState: fetchState,
                                  contextState: contextState,
                                ),
                              ),
                              dictionary,
                            ],
                          ),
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

class _TabBody extends StatefulWidget {
  const _TabBody({required this.child});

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
          t.space24,
          t.space16,
          t.space24,
          t.space24,
        ),
        child: widget.child,
      ),
    );
  }
}
