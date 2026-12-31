/// Bottom sheet or player margin panel: translation, definition, contextual translation.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:enjoy_player/core/application/app_language_catalog.dart';
import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/sheet_drag_handle.dart';
import 'package:enjoy_player/features/ai/application/ai_result_cache.dart';
import 'package:enjoy_player/features/lookup/application/lookup_credits_exhausted_provider.dart';
import 'package:enjoy_player/features/lookup/application/lookup_sheet_result_cache.dart';
import 'package:enjoy_player/features/lookup/application/lookup_target_languages.dart';
import 'package:enjoy_player/features/lookup/domain/lookup_request.dart';
import 'package:enjoy_player/features/lookup/presentation/sections/contextual_translation_lookup_section.dart';
import 'package:enjoy_player/features/lookup/presentation/sections/dictionary_lookup_section.dart';
import 'package:enjoy_player/features/lookup/presentation/sections/translation_lookup_section.dart';
import 'package:enjoy_player/features/lookup/presentation/widgets/lookup_action_pills.dart';
import 'package:enjoy_player/features/lookup/presentation/widgets/lookup_auth_banner.dart';
import 'package:enjoy_player/features/lookup/presentation/widgets/lookup_credits_banner.dart';
import 'package:enjoy_player/features/lookup/presentation/widgets/lookup_credits_chip.dart';
import 'package:enjoy_player/features/lookup/presentation/widgets/lookup_language_picker_row.dart';
import 'package:enjoy_player/features/lookup/presentation/widgets/lookup_source_context_block.dart';
import 'package:enjoy_player/features/player/presentation/widgets/player_margin.dart';
import 'package:enjoy_player/features/pronounce/application/pronounce_playback_controller.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

export 'package:enjoy_player/features/lookup/presentation/widgets/lookup_source_context_block.dart'
    show LookupSourceContextBlock, wholeWordIndexOf;

/// [bottomSheet] uses [DraggableScrollableSheet]; [dialog] uses a scroll view with bounded height.
enum DictionaryLookupPresentation { bottomSheet, dialog }

class DictionaryLookupSheet extends ConsumerStatefulWidget {
  const DictionaryLookupSheet({
    required this.request,
    this.presentation = DictionaryLookupPresentation.bottomSheet,
    this.onClose,
    super.key,
  });

  final LookupRequest request;
  final DictionaryLookupPresentation presentation;

  /// Closes the docked player margin; when null, Close pops this route.
  final VoidCallback? onClose;

  @override
  ConsumerState<DictionaryLookupSheet> createState() =>
      _DictionaryLookupSheetState();
}

class _DictionaryLookupSheetState extends ConsumerState<DictionaryLookupSheet> {
  late String _sourceLanguage;
  late String _targetLanguage;
  ScrollController? _dialogScroll;
  PronouncePlaybackController? _pronounce;

  static const double _hPad = 20;
  static final _log = logNamed('Lookup');

  String get _learningTag {
    final prefs = ref.read(appPreferencesCtrlProvider).value;
    return prefs?.effectiveLearningLanguage ?? kDefaultLearningLanguageTag;
  }

  @override
  void initState() {
    super.initState();
    _sourceLanguage = widget.request.sourceLanguage;
    _targetLanguage = widget.request.targetLanguage;
    _pronounce = ref.read(pronouncePlaybackControllerProvider.notifier);
    if (widget.presentation == DictionaryLookupPresentation.dialog) {
      _dialogScroll = ScrollController();
    }
  }

  @override
  void dispose() {
    unawaited(_pronounce?.stop() ?? Future<void>.value());
    _dialogScroll?.dispose();
    super.dispose();
  }

  void _changeSource(String next) {
    final l10n = AppLocalizations.of(context);
    final prev = _sourceLanguage;
    final override = resolveLookupSourceOverride(next);
    if (override != null) {
      if (tagsEqual(prev, override)) return;
      _evictPriorPair(prev, _targetLanguage);
      _stopPronounce();
      setState(() => _sourceLanguage = override);
      _log.info('lookup source $prev → $override');
      return;
    }
    AppNotice.info(context, l10n?.lookupSourceResetToLearning ?? '');
  }

  void _changeTarget(String next) {
    final prev = _targetLanguage;
    if (tagsEqual(prev, next)) return;
    _evictPriorPair(_sourceLanguage, prev);
    setState(() => _targetLanguage = next);
    _log.info('lookup target $prev → $next');
  }

  void _swapLanguages() {
    final prevSource = _sourceLanguage;
    final prevTarget = _targetLanguage;
    if (tagsEqual(prevSource, prevTarget)) return;
    _evictPriorPair(prevSource, prevTarget);
    _stopPronounce();
    setState(() {
      _sourceLanguage = prevTarget;
      _targetLanguage = prevSource;
    });
    _log.info('lookup swap $prevSource/$prevTarget → $prevTarget/$prevSource');
  }

  void _evictPriorPair(String source, String target) {
    if (source.isEmpty || target.isEmpty) return;
    if (tagsEqual(source, target)) return;
    unawaited(
      evictLookupCaches(
        translation: ref.read(aiTranslationCacheProvider),
        dictionary: ref.read(aiDictionaryCacheProvider),
        contextual: ref.read(aiContextualTranslationCacheProvider),
        sourceLanguage: source,
        targetLanguage: target,
      ),
    );
  }

  void _stopPronounce() {
    final ctrl = ref.read(pronouncePlaybackControllerProvider.notifier);
    _pronounce = ctrl;
    unawaited(ctrl.stop());
  }

  LookupRequest get _effectiveRequest => LookupRequest(
    selectedText: widget.request.selectedText,
    sourceLanguage: _sourceLanguage,
    targetLanguage: _targetLanguage,
    contextualContext: widget.request.contextualContext,
    mediaVocabularyContext: widget.request.mediaVocabularyContext,
  );

  Future<void> _copySelection(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    await Clipboard.setData(ClipboardData(text: widget.request.selectedText));
    if (!context.mounted) return;
    AppNotice.success(context, l10n.lookupCopySuccess);
  }

  Widget _mainColumn(ScrollController scrollCtrl) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final effectiveRequest = _effectiveRequest;
    final isSheet =
        widget.presentation == DictionaryLookupPresentation.bottomSheet;
    final closeAction = widget.onClose ?? () => Navigator.pop(context);
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = math.min(
          constraints.maxWidth,
          t.transcriptMaxListen + 2 * _hPad,
        );

        Widget constrain(Widget child) => Align(
          alignment: Alignment.topCenter,
          child: SizedBox(width: maxWidth, child: child),
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (isSheet) ...[
              const PaddedSheetDragHandle(),
              constrain(
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(_hPad, 0, 8, 0),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Text(
                          l10n.lookupSheetTitle.toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: tt.labelSmall?.copyWith(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            letterSpacing: enjoyLetterSpacing(
                              context,
                              11 * 0.09,
                            ),
                            color: t.ink3,
                          ),
                        ),
                      ),
                      const Flexible(
                        flex: 0,
                        child: LookupCreditsChip(inline: true),
                      ),
                      SizedBox(width: t.space4),
                      EnjoyIconButton(
                        icon: EnjoyIcons.close,
                        variant: EnjoyButtonVariant.ghost,
                        size: t.iconButtonSizePhone,
                        tooltip: l10n.lookupClose,
                        onPressed: closeAction,
                      ),
                    ],
                  ),
                ),
              ),
            ] else
              constrain(
                PlayerMarginHeader(
                  title: l10n.lookupSheetTitle,
                  onClose: closeAction,
                ),
              ),
            constrain(
              Padding(
                padding: EdgeInsets.fromLTRB(
                  _hPad,
                  isSheet ? 0 : 2,
                  _hPad,
                  t.space12,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: SelectableText(
                        widget.request.selectedText,
                        style: enjoyDisplayStyle(
                          context,
                          size: 28,
                          height: 1.15,
                          color: t.ink,
                        ),
                      ),
                    ),
                    if (!isSheet) ...[
                      SizedBox(width: t.space8),
                      const Padding(
                        padding: EdgeInsets.only(top: 4),
                        child: LookupCreditsChip(inline: true),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            constrain(
              Padding(
                padding: EdgeInsets.fromLTRB(_hPad, 0, _hPad, t.space12),
                child: LookupActionPillsRow(
                  request: effectiveRequest,
                  expandPills: isSheet,
                  onCopy: () => unawaited(_copySelection(context)),
                ),
              ),
            ),
            constrain(
              Padding(
                padding: EdgeInsets.fromLTRB(_hPad, 0, _hPad, t.space12),
                child: LookupLanguagePickerRow(
                  sourceLanguage: _sourceLanguage,
                  targetLanguage: _targetLanguage,
                  learningTag: _learningTag,
                  onSourceChanged: _changeSource,
                  onTargetChanged: _changeTarget,
                  onSwap: _swapLanguages,
                ),
              ),
            ),
            Divider(height: 1, color: t.line),
            Expanded(
              child: ListView(
                controller: scrollCtrl,
                padding: EdgeInsets.fromLTRB(
                  _hPad,
                  t.space12,
                  _hPad,
                  t.space24 + bottomInset,
                ),
                children: [
                  Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: t.transcriptMaxListen,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (widget.request.sourceContext != null)
                            LookupSourceContextBlock(
                              source: widget.request.sourceContext!,
                              word: widget.request.selectedText,
                            ),
                          const LookupAuthBanner(),
                          _LookupCreditsBannerSlot(bottomSpace: t.space8),
                          LookupAuthScope(
                            handledByBanner: true,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                TranslationLookupSection(
                                  request: effectiveRequest,
                                ),
                                SizedBox(height: t.space8),
                                DictionaryLookupSection(
                                  request: effectiveRequest,
                                ),
                                SizedBox(height: t.space8),
                                ContextualTranslationLookupSection(
                                  request: effectiveRequest,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.presentation == DictionaryLookupPresentation.dialog) {
      return _mainColumn(_dialogScroll!);
    }

    return DraggableScrollableSheet(
      initialChildSize: 0.65,
      minChildSize: 0.35,
      maxChildSize: 0.92,
      expand: false,
      builder: (ctx, scrollCtrl) => _mainColumn(scrollCtrl),
    );
  }
}

class _LookupCreditsBannerSlot extends ConsumerWidget {
  const _LookupCreditsBannerSlot({required this.bottomSpace});

  final double bottomSpace;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final creditsExhausted = ref.watch(lookupCreditsExhaustedProvider);
    if (creditsExhausted.isEmpty) return const SizedBox.shrink();
    final message =
        creditsExhausted[LookupSectionId.translation] ??
        creditsExhausted[LookupSectionId.dictionary] ??
        creditsExhausted[LookupSectionId.contextualTranslation] ??
        '';
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LookupCreditsBanner(message: message),
        SizedBox(height: bottomSpace),
      ],
    );
  }
}
