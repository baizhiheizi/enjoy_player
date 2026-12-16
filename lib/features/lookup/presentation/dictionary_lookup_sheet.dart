/// Bottom sheet or wide dialog: translation, definition (dictionary), contextual translation.
library;

import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:enjoy_player/core/application/app_language_catalog.dart';
import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/core/cache/lru_store.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/riverpod/async_value_x.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/sheet_drag_handle.dart';
import 'package:enjoy_player/features/ai/application/ai_result_cache.dart';
import 'package:enjoy_player/features/lookup/application/lookup_credits_exhausted_provider.dart';
import 'package:enjoy_player/features/lookup/application/lookup_sheet_result_cache.dart';
import 'package:enjoy_player/features/lookup/application/lookup_target_languages.dart';
import 'package:enjoy_player/features/lookup/domain/lookup_request.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_markup.dart';
import 'package:enjoy_player/features/lookup/presentation/sections/contextual_translation_lookup_section.dart';
import 'package:enjoy_player/features/lookup/presentation/sections/dictionary_lookup_section.dart';
import 'package:enjoy_player/features/lookup/presentation/sections/translation_lookup_section.dart';
import 'package:enjoy_player/features/lookup/presentation/widgets/lookup_credits_banner.dart';
import 'package:enjoy_player/features/lookup/presentation/widgets/lookup_credits_chip.dart';
import 'package:enjoy_player/features/lookup/presentation/widgets/lookup_language_picker_row.dart';
import 'package:enjoy_player/features/pronounce/application/pronounce_playback_controller.dart';
import 'package:enjoy_player/features/pronounce/domain/pronounce_target.dart';
import 'package:enjoy_player/features/pronounce/presentation/pronounce_icon_button.dart';
import 'package:enjoy_player/features/vocabulary/presentation/add_to_vocabulary_control.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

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
    final prefs = ref.read(appPreferencesCtrlProvider).valueOrNull;
    return prefs?.effectiveLearningLanguage ?? kDefaultLearningLanguageTag;
  }

  @override
  void initState() {
    super.initState();
    _sourceLanguage = widget.request.sourceLanguage;
    _targetLanguage = widget.request.targetLanguage;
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
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final effectiveRequest = _effectiveRequest;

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
            if (widget.presentation == DictionaryLookupPresentation.bottomSheet)
              const PaddedSheetDragHandle()
            else
              SizedBox(height: t.space8),
            constrain(
              Padding(
                padding: const EdgeInsetsDirectional.only(start: _hPad, end: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Text(
                        l10n.lookupSheetTitle,
                        style: tt.labelLarge?.copyWith(
                          color: scheme.onSurfaceVariant,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    PronounceIconButton(
                      text: widget.request.selectedText,
                      localeTag: _sourceLanguage,
                      surfaceId: PronounceSurfaceId.lookup,
                    ),
                    AddToVocabularyControl(request: effectiveRequest),
                    IconButton(
                      style: IconButton.styleFrom(
                        minimumSize: const Size(44, 44),
                        fixedSize: const Size(44, 44),
                        foregroundColor: scheme.onSurfaceVariant,
                      ),
                      tooltip: l10n.lookupCopy,
                      onPressed: () => _copySelection(context),
                      icon: const Icon(EnjoyIcons.copy, size: 18),
                    ),
                    IconButton(
                      style: IconButton.styleFrom(
                        minimumSize: const Size(44, 44),
                        fixedSize: const Size(44, 44),
                        foregroundColor: scheme.onSurfaceVariant,
                      ),
                      tooltip: l10n.lookupClose,
                      onPressed: widget.onClose ?? () => Navigator.pop(context),
                      icon: const Icon(EnjoyIcons.close, size: 20),
                    ),
                  ],
                ),
              ),
            ),
            constrain(
              Padding(
                padding: const EdgeInsets.fromLTRB(_hPad, 2, _hPad, 8),
                child: SelectableText(
                  widget.request.selectedText,
                  style: tt.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    height: 1.15,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
            ),
            constrain(
              Padding(
                padding: const EdgeInsets.fromLTRB(_hPad, 6, _hPad, 8),
                child: LookupLanguagePickerRow(
                  sourceLanguage: _sourceLanguage,
                  targetLanguage: _targetLanguage,
                  learningTag: _learningTag,
                  onSourceChanged: (v) => _changeSource(v),
                  onTargetChanged: (v) => _changeTarget(v),
                  onSwap: _swapLanguages,
                ),
              ),
            ),
            constrain(const LookupCreditsChip()),
            Divider(
              height: 1,
              color: scheme.outlineVariant.withValues(alpha: 0.2),
            ),
            Expanded(
              child: ListView(
                controller: scrollCtrl,
                padding: EdgeInsets.fromLTRB(
                  _hPad,
                  t.space12,
                  _hPad,
                  t.space24,
                ),
                children: [
                  if (widget.request.sourceContext != null)
                    LookupSourceContextBlock(
                      source: widget.request.sourceContext!,
                      word: widget.request.selectedText,
                    ),
                  Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: t.transcriptMaxListen,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _LookupCreditsBannerSlot(bottomSpace: t.space8),
                          TranslationLookupSection(request: effectiveRequest),
                          SizedBox(height: t.space8),
                          DictionaryLookupSection(request: effectiveRequest),
                          SizedBox(height: t.space8),
                          ContextualTranslationLookupSection(
                            request: effectiveRequest,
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
    _pronounce ??= ref.read(pronouncePlaybackControllerProvider.notifier);
    if (widget.presentation == DictionaryLookupPresentation.dialog) {
      return _mainColumn(_dialogScroll!);
    }

    return DraggableScrollableSheet(
      initialChildSize: 0.6,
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

final L1Store<String, RegExp> _wholeWordPatternCache = L1Store<String, RegExp>(
  capacity: 64,
);

/// First occurrence of [word] in [line] as a whole word — not inside a
/// longer run of letters (so `time` does not light up inside `timetable`).
/// Unicode-aware: a CJK glyph counts as a boundary.
int wholeWordIndexOf(String line, String word) {
  if (word.isEmpty) return -1;
  var pattern = _wholeWordPatternCache.peek(word);
  if (pattern == null) {
    pattern = RegExp(
      '(?<!\\p{L})${RegExp.escape(word)}(?!\\p{L})',
      caseSensitive: false,
      unicode: true,
    );
    _wholeWordPatternCache.put(word, pattern);
  }
  return line.indexOf(pattern);
}

/// The board's "In this audio · 0:20" block: the line the word came from,
/// with the looked-up word bolded.
class LookupSourceContextBlock extends StatelessWidget {
  const LookupSourceContextBlock({
    required this.source,
    required this.word,
    super.key,
  });

  final LookupSourceContext source;
  final String word;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context)!;
    final tt = Theme.of(context).textTheme;
    final heading = source.isVideo
        ? l10n.lookupInThisVideo(formatTranscriptTimestampMs(source.startMs))
        : l10n.lookupInThisAudio(formatTranscriptTimestampMs(source.startMs));
    final line = source.lineText;
    final matchIndex = wholeWordIndexOf(line, word);

    return Padding(
      key: const ValueKey('lookup-source-context'),
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            heading.toUpperCase(),
            style: tt.labelSmall?.copyWith(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 11 * 0.09,
              color: t.ink3,
            ),
          ),
          const SizedBox(height: 4),
          Text.rich(
            TextSpan(
              children: matchIndex < 0
                  ? [TextSpan(text: line)]
                  : [
                      TextSpan(text: line.substring(0, matchIndex)),
                      TextSpan(
                        text: line.substring(
                          matchIndex,
                          matchIndex + word.length,
                        ),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      TextSpan(text: line.substring(matchIndex + word.length)),
                    ],
            ),
            style: tt.bodyMedium?.copyWith(
              fontSize: 14.5,
              height: 1.45,
              color: t.ink2,
            ),
          ),
        ],
      ),
    );
  }
}
