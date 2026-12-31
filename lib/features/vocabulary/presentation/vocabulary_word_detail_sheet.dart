/// Word detail sheet opened from a VocabularyWordRow tap.
library;

import 'dart:async';

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/presentation/language_labels.dart';
import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/editorial_header.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/core/theme/widgets/sheet_drag_handle.dart';
import 'package:enjoy_player/core/utils/ipa_formatter.dart';
import 'package:enjoy_player/features/ai/presentation/widgets/dictionary_senses_view.dart';
import 'package:enjoy_player/features/pronounce/domain/pronounce_target.dart';
import 'package:enjoy_player/features/pronounce/presentation/pronounce_icon_button.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_providers.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_source_title.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_explanation_codec.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_models.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_relative_review.dart';
import 'package:enjoy_player/features/vocabulary/presentation/vocabulary_l10n.dart';
import 'package:enjoy_player/features/vocabulary/presentation/vocabulary_text_style.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Opens the detail sheet (bottom sheet on phone, dialog on wide panes) for [item].
Future<void> showVocabularyWordDetailSheet(
  BuildContext context, {
  required VocabularyItem item,
  DateTime? now,
}) {
  final t = EnjoyThemeTokens.of(context);
  final isSheet = MediaQuery.sizeOf(context).width < t.breakpointCompact;
  return showEnjoyAdaptiveSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) =>
        VocabularyWordDetailSheet(item: item, isSheet: isSheet, now: now),
  );
}

class VocabularyWordDetailSheet extends ConsumerStatefulWidget {
  const VocabularyWordDetailSheet({
    super.key,
    required this.item,
    required this.isSheet,
    this.now,
  });

  final VocabularyItem item;
  final bool isSheet;
  final DateTime? now;

  @override
  ConsumerState<VocabularyWordDetailSheet> createState() =>
      _VocabularyWordDetailSheetState();
}

class _VocabularyWordDetailSheetState
    extends ConsumerState<VocabularyWordDetailSheet> {
  List<VocabularyContext>? _contexts;
  bool _loadingContexts = true;
  bool _deleting = false;

  @override
  void initState() {
    super.initState();
    unawaited(_loadContexts());
  }

  Future<void> _loadContexts() async {
    try {
      final list = await ref
          .read(vocabularyRepositoryProvider)
          .getContextsForItem(widget.item.id);
      if (!mounted) return;
      setState(() {
        _contexts = list;
        _loadingContexts = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _contexts = const [];
        _loadingContexts = false;
      });
    }
  }

  Future<void> _confirmDelete() async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showEnjoyConfirmDialog(
      context: context,
      title: l10n.vocabularyConfirmDeleteTitle,
      message: l10n.vocabularyConfirmDeleteBody,
      confirmLabel: l10n.vocabularyDelete,
      cancelLabel: l10n.vocabularyCancel,
      destructive: true,
    );
    if (confirmed != true || !mounted) return;
    setState(() => _deleting = true);
    try {
      await ref.read(vocabularyRepositoryProvider).deleteItem(widget.item.id);
      if (!mounted) return;
      if (ModalRoute.of(context)?.isCurrent == true) {
        Navigator.of(context).pop();
      }
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final item = widget.item;
    final dictionary = decodeDictionaryExplanation(item.explanation);
    final ipa = dictionary?.ipa == null
        ? ''
        : formatIpaWithSlashes(dictionary!.ipa!);
    final relative = relativeNextReviewLabel(
      nextReviewAt: item.nextReviewAt,
      now: widget.now ?? DateTime.now(),
    );
    final statusColor = switch (item.status) {
      VocabularyStatus.new_ => t.vocabNew,
      VocabularyStatus.learning => t.vocabLearning,
      VocabularyStatus.reviewing => t.vocabReviewing,
      VocabularyStatus.mastered => t.vocabMastered,
    };
    final maxHeight = MediaQuery.sizeOf(context).height * 0.85;

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.isSheet) const PaddedSheetDragHandle(),
            Padding(
              padding: EdgeInsets.fromLTRB(
                t.space20,
                widget.isSheet ? t.space4 : t.space20,
                t.space12,
                t.space12,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.word,
                          style: enjoyDisplayStyle(
                            context,
                            size: 28,
                            color: t.ink,
                            height: 1.15,
                          ),
                        ),
                        if (ipa.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            ipa,
                            style: enjoyIpaStyle(
                              context,
                              size: 13.5,
                              color: t.ink3,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  PronounceIconButton(
                    text: item.word,
                    localeTag: item.language,
                    surfaceId: PronounceSurfaceId.lookup,
                    compact: true,
                    label: l10n.vocabularyPronounce,
                  ),
                  EnjoyIconButton(
                    icon: EnjoyIcons.close,
                    variant: EnjoyButtonVariant.ghost,
                    size: widget.isSheet ? t.iconButtonSizePhone : 36,
                    tooltip: l10n.lookupClose,
                    onPressed: _deleting
                        ? null
                        : () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: t.space20),
              child: Wrap(
                spacing: t.space8,
                runSpacing: t.space8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: ShapeDecoration(
                      color: t.sunk,
                      shape: const StadiumBorder(),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: statusColor,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          vocabularyStatusLabel(l10n, item.status),
                          style: tt.labelSmall?.copyWith(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: t.ink2,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: ShapeDecoration(
                      color: t.sunk,
                      shape: const StadiumBorder(),
                    ),
                    child: Text(
                      focusLanguageLabel(l10n, item.language),
                      style: tt.labelSmall?.copyWith(
                        fontSize: 12.5,
                        color: t.ink2,
                      ),
                    ),
                  ),
                  Text(
                    vocabularyRelativeLabel(l10n, relative),
                    style: tt.labelSmall?.copyWith(
                      fontSize: 12.5,
                      fontWeight:
                          relative is RelativeNextReviewOverdue ||
                              relative is RelativeNextReviewToday
                          ? FontWeight.w600
                          : FontWeight.w500,
                      color: relative is RelativeNextReviewOverdue
                          ? t.danger
                          : t.ink3,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(height: t.space12),
            Divider(height: 1, thickness: 1, color: t.line),
            Flexible(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  t.space20,
                  t.space16,
                  t.space20,
                  t.space16,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (dictionary != null && dictionary.senses.isNotEmpty) ...[
                      EnjoyOverline(l10n.vocabularyDictionary),
                      SizedBox(height: t.space8),
                      DictionarySensesView(result: dictionary),
                      SizedBox(height: t.space20),
                    ],
                    EnjoyOverline(l10n.vocabularyContext),
                    SizedBox(height: t.space8),
                    if (_loadingContexts)
                      Padding(
                        padding: EdgeInsets.symmetric(vertical: t.space16),
                        child: Center(
                          child: LoadingIcon(size: 20, color: t.brandInk),
                        ),
                      )
                    else if (_contexts == null || _contexts!.isEmpty)
                      Text(
                        l10n.vocabularyNoContextAvailable,
                        style: tt.bodyMedium?.copyWith(color: t.ink3),
                      )
                    else
                      for (final ctx in _contexts!) ...[
                        _DetailContextCard(word: item.word, contextItem: ctx),
                        SizedBox(height: t.space8),
                      ],
                  ],
                ),
              ),
            ),
            Divider(height: 1, thickness: 1, color: t.line),
            Padding(
              padding: EdgeInsets.fromLTRB(
                t.space20,
                t.space12,
                t.space20,
                t.space16 + MediaQuery.paddingOf(context).bottom,
              ),
              child: Row(
                children: [
                  _DangerGhostDeleteButton(
                    label: l10n.vocabularyDelete,
                    disabled: _deleting,
                    minHeight:
                        MediaQuery.sizeOf(context).width < t.breakpointCompact
                        ? t.iconButtonSizePhone
                        : t.controlHeight,
                    onPressed: () => unawaited(_confirmDelete()),
                  ),
                  const Spacer(),
                  EnjoyButton.secondary(
                    onPressed: _deleting
                        ? null
                        : () => Navigator.of(context).pop(),
                    child: Text(l10n.vocabularyDone),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailContextCard extends ConsumerWidget {
  const _DetailContextCard({required this.word, required this.contextItem});

  final String word;
  final VocabularyContext contextItem;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final manual = contextItem.ebookLocator?.isManual ?? false;
    final titleAsync = manual
        ? null
        : ref.watch(vocabularySourceTitleProvider(contextItem.sourceId));
    final sourceTitle = manual
        ? l10n.vocabularyManualSource
        : titleAsync?.asData?.value;
    final contextual = decodeContextualExplanation(contextItem.explanation);
    final doc = contextual == null
        ? null
        : parseContextualMarkdownDocument(contextual.translatedText);

    final baseStyle =
        tt.bodyMedium?.copyWith(fontSize: 14.5, height: 1.5, color: t.ink2) ??
        TextStyle(fontSize: 14.5, height: 1.5, color: t.ink2);
    final highlightStyle = baseStyle.copyWith(
      fontWeight: FontWeight.w600,
      color: t.ink,
      backgroundColor: t.originalSoft,
    );

    return DecoratedBox(
      decoration: ShapeDecoration(
        color: t.sunk,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(t.radiusTile),
          side: BorderSide(color: t.line),
        ),
      ),
      child: Padding(
        padding: EdgeInsets.all(t.space12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text.rich(
              TextSpan(
                children: highlightVocabularyWord(
                  text: contextItem.text,
                  word: word,
                  base: baseStyle,
                  highlight: highlightStyle,
                ),
              ),
            ),
            if (doc != null && doc.preamble.isNotEmpty) ...[
              SizedBox(height: t.space8),
              Text(
                doc.preamble,
                style: tt.bodySmall?.copyWith(
                  fontSize: 13.5,
                  height: 1.45,
                  color: t.ink,
                ),
              ),
            ],
            if (sourceTitle != null || contextItem.locator != null) ...[
              SizedBox(height: t.space8),
              Text(
                [
                  ?sourceTitle,
                  if (contextItem.locator != null)
                    l10n.vocabularyLocatorLabel(
                      formatVocabularyMmSs(contextItem.locator!.start),
                      formatVocabularyDurationSec(
                        contextItem.locator!.duration,
                      ),
                    ),
                ].join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: tt.labelSmall?.copyWith(
                  fontSize: 11.5,
                  color: t.ink3,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DangerGhostDeleteButton extends StatelessWidget {
  const _DangerGhostDeleteButton({
    required this.label,
    required this.disabled,
    required this.minHeight,
    required this.onPressed,
  });

  final String label;
  final bool disabled;
  final double minHeight;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final fg = disabled ? t.ink3.withValues(alpha: 0.45) : t.danger;
    return EnjoyPressable(
      onTap: disabled ? null : onPressed,
      borderRadius: BorderRadius.circular(t.radiusControl),
      semanticsLabel: label,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: minHeight),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: t.space12, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(EnjoyIcons.delete, size: 17, color: fg),
              const SizedBox(width: 7),
              Text(
                label,
                style: tt.labelLarge?.copyWith(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  letterSpacing: enjoyLetterSpacing(context, -0.1),
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
