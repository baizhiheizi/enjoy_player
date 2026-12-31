/// All Words (the `Vocabulary` board): search + status / language filters
/// and the word table — word, IPA, first context, status chip, next review,
/// language, hover delete, and detail sheet on tap.
library;

import 'dart:async';

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/interaction/mouse_tracker_safe.dart';
import 'package:enjoy_player/core/presentation/language_labels.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_filter_pill.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/core/utils/ipa_formatter.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_list_controller.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_providers.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_explanation_codec.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_models.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_relative_review.dart';
import 'package:enjoy_player/features/vocabulary/presentation/vocabulary_l10n.dart';
import 'package:enjoy_player/features/vocabulary/presentation/vocabulary_word_detail_sheet.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

part 'vocabulary_word_toolbar.dart';

const double _kSearchWidthDesktop = 260;
const double _kToolbarHeightDesktop = 36;
const double _kToolbarHeightPhone = 44;
const double _kLanguageColumnWidth = 72;

Color vocabularyStatusColor(EnjoyThemeTokens t, VocabularyStatus status) =>
    switch (status) {
      VocabularyStatus.new_ => t.vocabNew,
      VocabularyStatus.learning => t.vocabLearning,
      VocabularyStatus.reviewing => t.vocabReviewing,
      VocabularyStatus.mastered => t.vocabMastered,
    };

class VocabularyWordRow extends ConsumerStatefulWidget {
  const VocabularyWordRow({
    super.key,
    required this.item,
    this.compact,
    this.first = false,
    this.last = false,
    this.now,
  });

  final VocabularyItem item;
  final bool? compact;
  final bool first;
  final bool last;
  final DateTime? now;

  @override
  ConsumerState<VocabularyWordRow> createState() => _VocabularyWordRowState();
}

class _VocabularyWordRowState extends ConsumerState<VocabularyWordRow> {
  bool _hovered = false;
  bool _deleteFocused = false;

  void _setHovered(bool value) {
    runOutsideMouseTrackerIfMounted(() => mounted, () {
      if (_hovered == value) return;
      setState(() => _hovered = value);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final item = widget.item;
    final context0 = ref.watch(
      vocabularyFirstContextsProvider.select((v) => v.value?[item.id]),
    );
    final dictionary = decodeDictionaryExplanation(item.explanation);
    final ipa = dictionary?.ipa == null
        ? ''
        : formatIpaWithSlashes(dictionary!.ipa!);
    final relative = relativeNextReviewLabel(
      nextReviewAt: item.nextReviewAt,
      now: widget.now ?? DateTime.now(),
    );
    final urgent =
        relative is RelativeNextReviewOverdue ||
        relative is RelativeNextReviewToday;
    final dueColor = relative is RelativeNextReviewOverdue
        ? t.danger
        : urgent
        ? t.ink
        : t.ink3;

    final isCompact =
        widget.compact ??
        (MediaQuery.sizeOf(context).width < t.breakpointMedium);

    final headwordRow = Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Flexible(
          child: Text(
            item.word,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: enjoyDisplayStyle(
              context,
              size: isCompact ? 19 : 20,
              color: t.ink,
              height: 1.2,
            ),
          ),
        ),
        if (ipa.isNotEmpty) ...[
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              ipa,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: enjoyIpaStyle(context, size: 13, color: t.ink3),
            ),
          ),
        ],
      ],
    );

    final wordColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        headwordRow,
        if (context0 != null && context0.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            context0,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: tt.bodySmall?.copyWith(fontSize: 13, color: t.ink3),
          ),
        ],
        if (isCompact) ...[
          const SizedBox(height: 6),
          Row(
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: vocabularyStatusColor(t, item.status),
                  borderRadius: BorderRadius.circular(2.5),
                ),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  vocabularyStatusLabel(l10n, item.status),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tt.labelSmall?.copyWith(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: t.ink2,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Text('·', style: tt.labelSmall?.copyWith(color: t.ink3)),
              ),
              Text(
                languageCodeLabel(item.language),
                style: enjoyMonoStyle(
                  context,
                  size: 11,
                  weight: FontWeight.w600,
                  color: t.ink3,
                ),
              ),
            ],
          ),
        ],
      ],
    );

    final due = Text(
      vocabularyRelativeLabel(l10n, relative),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: tt.bodySmall?.copyWith(
        fontSize: 13,
        color: dueColor,
        fontWeight: urgent ? FontWeight.w600 : FontWeight.w400,
      ),
    );

    final deleteVisible = _hovered || _deleteFocused;
    final delete = Focus(
      onFocusChange: (focused) {
        if (mounted) setState(() => _deleteFocused = focused);
      },
      child: AnimatedOpacity(
        duration: enjoyMotionDuration(context, t.motionFast),
        opacity: deleteVisible ? 1.0 : 0.0,
        child: Tooltip(
          message: l10n.vocabularyDelete,
          child: EnjoyPressable(
            onTap: () => unawaited(_confirmDelete(context)),
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              width: 36,
              height: 36,
              child: Icon(EnjoyIcons.delete, size: 17, color: t.ink3),
            ),
          ),
        ),
      ),
    );

    final rowRadius = BorderRadius.vertical(
      top: widget.first ? Radius.circular(t.radiusCard) : Radius.zero,
      bottom: widget.last ? Radius.circular(t.radiusCard) : Radius.zero,
    );

    return MouseRegion(
      onEnter: (_) => _setHovered(true),
      onExit: (_) => _setHovered(false),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: widget.last
              ? null
              : Border(bottom: BorderSide(color: t.line)),
        ),
        child: ClipRSuperellipse(
          borderRadius: rowRadius,
          child: EnjoyPressable(
            onTap: () => unawaited(
              showVocabularyWordDetailSheet(
                context,
                item: item,
                now: widget.now,
              ),
            ),
            borderRadius: rowRadius,
            pressedScale: 1,
            child: Padding(
              padding: EdgeInsetsDirectional.fromSTEB(
                isCompact ? 16 : 22,
                14,
                isCompact ? 12 : 16,
                14,
              ),
              child: isCompact
                  ? Row(
                      children: [
                        Expanded(child: wordColumn),
                        const SizedBox(width: 12),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 96),
                          child: due,
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          EnjoyIcons.chevronRightDirectional,
                          size: 16,
                          color: t.ink3,
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        Expanded(child: wordColumn),
                        const SizedBox(width: 16),
                        SizedBox(
                          width: 120,
                          child: Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: _StatusChip(status: item.status),
                          ),
                        ),
                        const SizedBox(width: 16),
                        SizedBox(width: 110, child: due),
                        const SizedBox(width: 16),
                        SizedBox(
                          width: _kLanguageColumnWidth,
                          child: Text(
                            languageCodeLabel(item.language),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: enjoyMonoStyle(
                              context,
                              size: 11,
                              weight: FontWeight.w600,
                              color: t.ink3,
                            ),
                          ),
                        ),
                        delete,
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showEnjoyConfirmDialog(
      context: context,
      title: l10n.vocabularyConfirmDeleteTitle,
      message: l10n.vocabularyConfirmDeleteBody,
      confirmLabel: l10n.vocabularyDelete,
      cancelLabel: l10n.vocabularyCancel,
      destructive: true,
    );
    if (confirmed != true) return;
    await ref.read(vocabularyRepositoryProvider).deleteItem(widget.item.id);
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});

  final VocabularyStatus status;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context)!;
    return Container(
      height: 26,
      padding: const EdgeInsets.symmetric(horizontal: 10),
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
          Flexible(
            child: Text(
              vocabularyStatusLabel(l10n, status),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: t.ink2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
