/// Vocabulary (the `Vocabulary` board): header with Export to Anki and
/// Review due, the due card beside the status breakdown, then All Words
/// (search, filters, word table) or Review (due card + custom review).
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:enjoy_player/core/layout/enjoy_page_kind.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/riverpod/async_value_x.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/editorial_header.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_page.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_refresh_indicator.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_segmented_control.dart';
import 'package:enjoy_player/core/utils/sliver_key_index.dart';
import 'package:enjoy_player/core/window/desktop_window.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/sync/application/sync_controller.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_providers.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_models.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_session_selection.dart';
import 'package:enjoy_player/features/vocabulary/presentation/vocabulary_add_word_sheet.dart';
import 'package:enjoy_player/features/vocabulary/presentation/vocabulary_anki_export_dialog.dart';
import 'package:enjoy_player/features/vocabulary/presentation/vocabulary_word_list.dart';
import 'package:enjoy_player/features/vocabulary/presentation/widgets/vocabulary_empty_states.dart';
import 'package:enjoy_player/features/vocabulary/presentation/widgets/vocabulary_review_launch.dart';
import 'package:enjoy_player/features/vocabulary/presentation/widgets/vocabulary_review_tab.dart';
import 'package:enjoy_player/features/vocabulary/presentation/widgets/vocabulary_stats_cards.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

enum _VocabularyTab { words, review }

const double _kPhoneBelow = 600;

class VocabularyScreen extends ConsumerStatefulWidget {
  const VocabularyScreen({super.key});

  @override
  ConsumerState<VocabularyScreen> createState() => _VocabularyScreenState();
}

class _VocabularyScreenState extends ConsumerState<VocabularyScreen> {
  _VocabularyTab _tab = _VocabularyTab.words;
  bool _syncing = false;

  Future<void> _onRefresh() async {
    if (ref.read(authCtrlProvider).valueOrNull is! AuthSignedIn) return;
    setState(() => _syncing = true);
    try {
      final result = await ref.read(syncCtrlProvider.notifier).pullVocabulary();
      if (!mounted) return;
      if (!result.success) {
        final l10n = AppLocalizations.of(context)!;
        AppNotice.warning(
          context,
          l10n.syncSnackIssues(result.synced, result.failed),
        );
      }
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final stats = ref.watch(vocabularyStatsProvider);
    final itemsAsync = ref.watch(vocabularyItemsProvider);

    return EnjoyPage(
      kind: EnjoyPageKind.browse,
      body: (context, metrics) {
        final inset = metrics.horizontalInset;
        final phone = metrics.paneWidth < _kPhoneBelow;

        final List<Widget> content;
        if (itemsAsync.isLoading && itemsAsync.valueOrNull == null) {
          content = const [
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(child: LoadingIcon(size: 28, strokeWidth: 2.5)),
            ),
          ];
        } else if (stats.total == 0) {
          content = [
            SliverFillRemaining(
              hasScrollBody: false,
              child: VocabularyEmptyState(
                kind: VocabularyEmptyKind.noWords,
                action: () => unawaited(showVocabularyAddWordSheet(context)),
                actionLabel: l10n.vocabularyAddWord,
                physics: const BouncingScrollPhysics(),
              ),
            ),
          ];
        } else {
          content = [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(inset, 30, inset, 0),
              sliver: SliverToBoxAdapter(
                child: VocabularyStatsRow(stats: stats),
              ),
            ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(inset, 32, inset, 16),
              sliver: SliverToBoxAdapter(
                child: Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    EnjoySegmentedControl<_VocabularyTab>(
                      segments: [
                        EnjoySegment(
                          value: _VocabularyTab.words,
                          label: l10n.vocabularyAllWords,
                        ),
                        EnjoySegment(
                          value: _VocabularyTab.review,
                          label: l10n.vocabularyReview,
                        ),
                      ],
                      value: _tab,
                      onChanged: (v) => setState(() => _tab = v),
                    ),
                    if (phone) const _AddWordButton(compact: true),
                    if (_tab == _VocabularyTab.words)
                      const VocabularyWordToolbar(),
                  ],
                ),
              ),
            ),
            if (_tab == _VocabularyTab.words)
              _VocabularyWordsSliver(inset: inset, compact: phone)
            else
              SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: inset),
                sliver: SliverToBoxAdapter(
                  child: VocabularyReviewTab(stats: stats),
                ),
              ),
          ];
        }

        return EnjoyRefreshIndicator(
          onRefresh: _onRefresh,
          notificationPredicate: (notification) => notification.depth <= 1,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: EditorialHeader(
                  widthMode: EditorialHeaderWidthMode.browse,
                  overline: l10n.vocabularyOverline,
                  title: l10n.vocabularyTitle,
                  titleAccessory: phone
                      ? null
                      : const _AddWordButton(compact: false),
                  trailing: _HeaderActions(
                    due: stats.due,
                    compact: phone,
                    syncing: _syncing,
                    onRefresh: () => unawaited(_onRefresh()),
                  ),
                ),
              ),
              ...content,
              const SliverToBoxAdapter(child: SizedBox(height: 72)),
            ],
          ),
        );
      },
    );
  }
}

class _VocabularyWordsSliver extends ConsumerWidget {
  const _VocabularyWordsSliver({required this.inset, required this.compact});

  final double inset;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final visible = ref.watch(vocabularyVisibleItemsProvider);
    if (visible.isEmpty) {
      return const SliverToBoxAdapter(
        child: SizedBox(
          height: 320,
          child: VocabularyEmptyState(
            kind: VocabularyEmptyKind.noMatches,
            physics: BouncingScrollPhysics(),
          ),
        ),
      );
    }
    final t = EnjoyThemeTokens.of(context);
    final now = DateTime.now();
    return SliverPadding(
      padding: EdgeInsets.symmetric(horizontal: inset),
      sliver: DecoratedSliver(
        decoration: ShapeDecoration(
          color: t.paper,
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(t.radiusCard),
            side: BorderSide(color: t.line),
          ),
        ),
        sliver: SliverList.builder(
          itemCount: visible.length,
          findChildIndexCallback: sliverPrefixedIdLookup<VocabularyItem>(
            items: visible,
            prefix: 'vocab-',
            idOf: (item) => item.id,
          ),
          itemBuilder: (context, index) => VocabularyWordRow(
            key: ValueKey<String>('vocab-${visible[index].id}'),
            item: visible[index],
            compact: compact,
            last: index == visible.length - 1,
            now: now,
          ),
        ),
      ),
    );
  }
}

class _HeaderActions extends ConsumerWidget {
  const _HeaderActions({
    required this.due,
    required this.compact,
    required this.syncing,
    required this.onRefresh,
  });

  final int due;
  final bool compact;
  final bool syncing;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final cs = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (isDesktop) ...[
          if (syncing)
            SizedBox(
              width: 40,
              height: 40,
              child: Center(child: LoadingIcon(size: 18, color: cs.primary)),
            )
          else
            EnjoyIconButton(
              icon: EnjoyIcons.refresh,
              tooltip: l10n.lookupRefresh,
              onPressed: onRefresh,
            ),
          const SizedBox(width: 8),
        ],
        if (!compact) ...[
          EnjoyButton.secondary(
            icon: EnjoyIcons.download,
            onPressed: () => showVocabularyAnkiExportDialog(context),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(l10n.vocabularyExportToAnki),
                const SizedBox(width: 8),
                Container(
                  height: 20,
                  padding: const EdgeInsets.symmetric(horizontal: 7),
                  alignment: Alignment.center,
                  decoration: ShapeDecoration(
                    gradient: t.brand,
                    shape: const StadiumBorder(),
                  ),
                  child: Text(
                    l10n.vocabularyProBadge,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
        ],
        if (due > 0)
          EnjoyButton.brand(
            onPressed: () => startVocabularyReview(
              context,
              ref,
              const ReviewSelectionOptions(mode: VocabularyReviewMode.due),
            ),
            child: Text(l10n.vocabularyReviewDueAction(due)),
          ),
      ],
    );
  }
}

/// Manual-entry action: beside the page title on wide panes (it wraps under
/// the title when the header is crowded), in the segmented-control row on
/// phones, where the small size keeps it on the same line.
class _AddWordButton extends StatelessWidget {
  const _AddWordButton({required this.compact});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return EnjoyButton.secondary(
      icon: EnjoyIcons.add,
      size: compact ? EnjoyButtonSize.small : EnjoyButtonSize.medium,
      onPressed: () => unawaited(showVocabularyAddWordSheet(context)),
      child: Text(l10n.vocabularyAddWord),
    );
  }
}
