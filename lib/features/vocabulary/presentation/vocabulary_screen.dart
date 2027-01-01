/// Vocabulary (the `Vocabulary` board): responsive header with Anki export,
/// Add word, Sync, and Review due; due + status cards; then All Words
/// (search, filters, word table) or Review (due card + custom review).
library;

import 'dart:async';

import 'package:enjoy_player/core/layout/enjoy_page_kind.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/editorial_header.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_avatar.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_page.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_refresh_indicator.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_segmented_control.dart';
import 'package:enjoy_player/core/theme/widgets/error_state.dart';
import 'package:enjoy_player/core/theme/widgets/skeleton_primitives.dart';
import 'package:enjoy_player/core/utils/sliver_key_index.dart';
import 'package:enjoy_player/core/window/desktop_window.dart';
import 'package:enjoy_player/features/auth/application/account_session_provider.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/sync/application/sync_controller.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_list_controller.dart';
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
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

part 'vocabulary_screen_chrome.dart';

enum _VocabularyTab { words, review }

const double _kWideHeaderActionsMinWidth = 900;

class VocabularyScreen extends ConsumerStatefulWidget {
  const VocabularyScreen({super.key});

  @override
  ConsumerState<VocabularyScreen> createState() => _VocabularyScreenState();
}

class _VocabularyScreenState extends ConsumerState<VocabularyScreen> {
  _VocabularyTab _tab = _VocabularyTab.words;
  bool _syncing = false;

  Future<void> _onRefresh({bool notifySignedOut = false}) async {
    if (ref.read(authCtrlProvider).value is! AuthSignedIn) {
      if (notifySignedOut && mounted) {
        AppNotice.info(
          context,
          AppLocalizations.of(context)!.vocabularySyncRequiresSignIn,
        );
      }
      return;
    }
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

  void _onSelectStatus(VocabularyStatus status) {
    final current = ref.read(vocabularyListFiltersProvider).status;
    ref
        .read(vocabularyListFiltersProvider.notifier)
        .setStatus(current == status ? null : status);
    if (_tab != _VocabularyTab.words) {
      setState(() => _tab = _VocabularyTab.words);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final itemsAsync = ref.watch(vocabularyItemsProvider);
    final stats = ref.watch(vocabularyStatsProvider);
    final signedIn = ref.watch(authIsSignedInProvider);
    final activeStatus = ref.watch(
      vocabularyListFiltersProvider.select((f) => f.status),
    );
    final isInitialLoading = itemsAsync.isLoading && itemsAsync.value == null;
    final isInitialError = itemsAsync.hasError && itemsAsync.value == null;
    final canPop = Navigator.of(context).canPop();

    return EnjoyPage(
      kind: EnjoyPageKind.browse,
      body: (context, metrics) {
        final inset = metrics.horizontalInset;
        final phone = metrics.paneWidth < t.breakpointCompact;
        final wideHeader = metrics.paneWidth >= _kWideHeaderActionsMinWidth;
        final mediumHeader = !phone && !wideHeader;
        final compactRow = metrics.paneWidth < t.breakpointMedium;
        final showMobileBack = canPop && metrics.paneWidth < t.breakpointRail;
        final hasBodyContent =
            !isInitialLoading && !isInitialError && stats.total > 0;

        final List<Widget> content;
        if (isInitialLoading) {
          content = [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(inset, 24, inset, 24),
              sliver: SliverToBoxAdapter(
                child: _VocabularyLoadingSkeleton(narrow: phone),
              ),
            ),
          ];
        } else if (isInitialError) {
          content = [
            SliverFillRemaining(
              hasScrollBody: false,
              child: ErrorState(
                message: l10n.errorGenericLoadFailed,
                onRetry: () => ref.invalidate(vocabularyItemsProvider),
              ),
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
          final tabSwitch = EnjoySegmentedControl<_VocabularyTab>(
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
          );

          content = [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(inset, phone ? 16 : 26, inset, 0),
              sliver: SliverToBoxAdapter(
                child: VocabularyStatsRow(
                  stats: stats,
                  activeStatus: _tab == _VocabularyTab.words
                      ? activeStatus
                      : null,
                  onTapDue: () => unawaited(
                    startVocabularyReview(
                      context,
                      ref,
                      const ReviewSelectionOptions(
                        mode: VocabularyReviewMode.due,
                      ),
                    ),
                  ),
                  onSelectStatus: _onSelectStatus,
                ),
              ),
            ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(inset, phone ? 22 : 30, inset, 16),
              sliver: SliverToBoxAdapter(
                child: phone
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: tabSwitch,
                          ),
                          if (_tab == _VocabularyTab.words) ...[
                            const SizedBox(height: 12),
                            const VocabularyWordToolbar(compact: true),
                          ],
                        ],
                      )
                    : Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          tabSwitch,
                          if (_tab == _VocabularyTab.words)
                            const VocabularyWordToolbar(),
                        ],
                      ),
              ),
            ),
            if (_tab == _VocabularyTab.words)
              _VocabularyWordsSliver(inset: inset, compact: compactRow)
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
              if (showMobileBack)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsetsDirectional.fromSTEB(
                      inset - 8,
                      t.space8,
                      inset,
                      0,
                    ),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: EnjoyIconButton(
                        key: const ValueKey('vocabulary-back-button'),
                        icon: EnjoyIcons.back,
                        variant: EnjoyButtonVariant.ghost,
                        size: t.iconButtonSizePhone,
                        tooltip: MaterialLocalizations.of(context)
                            .backButtonTooltip,
                        onPressed: () {
                          if (context.canPop()) {
                            context.pop();
                          } else {
                            Navigator.of(context).maybePop();
                          }
                        },
                      ),
                    ),
                  ),
                ),
              SliverToBoxAdapter(
                child: EditorialHeader(
                  metrics: metrics,
                  widthMode: EditorialHeaderWidthMode.browse,
                  overline: l10n.vocabularyOverline,
                  title: l10n.vocabularyTitle,
                  padding: showMobileBack
                      ? EdgeInsets.fromLTRB(inset, t.space4, inset, t.space12)
                      : null,
                  trailing: mediumHeader
                      ? null
                      : _HeaderActions(
                          due: stats.due,
                          compact: phone,
                          signedIn: signedIn,
                          syncing: _syncing,
                          onRefresh: () => unawaited(_onRefresh()),
                          onMobileSync: () =>
                              unawaited(_onRefresh(notifySignedOut: true)),
                        ),
                ),
              ),
              if (mediumHeader)
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(inset, 0, inset, t.space12),
                  sliver: SliverToBoxAdapter(
                    child: _HeaderActionsWrap(
                      due: stats.due,
                      signedIn: signedIn,
                      syncing: _syncing,
                      onRefresh: () => unawaited(_onRefresh()),
                    ),
                  ),
                ),
              if (phone && stats.due > 0 && _tab == _VocabularyTab.words)
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(inset, 0, inset, t.space12),
                  sliver: SliverToBoxAdapter(
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: EnjoyButton.brand(
                        key: const ValueKey('vocabulary-mobile-review-due'),
                        onPressed: () => startVocabularyReview(
                          context,
                          ref,
                          const ReviewSelectionOptions(
                            mode: VocabularyReviewMode.due,
                          ),
                        ),
                        child: Text(l10n.vocabularyReviewDueAction(stats.due)),
                      ),
                    ),
                  ),
                ),
              ...content,
              if (hasBodyContent)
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
    final l10n = AppLocalizations.of(context)!;
    final visible = ref.watch(vocabularyVisibleItemsProvider);
    if (visible.isEmpty) {
      return SliverToBoxAdapter(
        child: VocabularyEmptyState(
          kind: VocabularyEmptyKind.noMatches,
          action: () {
            final ctrl = ref.read(vocabularyListFiltersProvider.notifier);
            ctrl.setStatus(null);
            ctrl.setLanguage(null);
            ctrl.clearQuery();
          },
          actionLabel: l10n.vocabularyClearFilters,
          physics: const NeverScrollableScrollPhysics(),
        ),
      );
    }
    final now = DateTime.now();
    final hasHeader = !compact;
    final headerOffset = hasHeader ? 1 : 0;
    final idLookup = sliverPrefixedIdLookup<VocabularyItem>(
      items: visible,
      prefix: 'vocab-',
      idOf: (item) => item.id,
    );
    return SliverPadding(
      padding: EdgeInsets.symmetric(horizontal: inset),
      sliver: DecoratedSliver(
        decoration: enjoyCardDecoration(context),
        sliver: SliverList.builder(
          itemCount: visible.length + headerOffset,
          findChildIndexCallback: (key) {
            if (hasHeader && key == const ValueKey('vocab-table-header')) {
              return 0;
            }
            final idx = idLookup(key);
            return idx == null ? null : idx + headerOffset;
          },
          itemBuilder: (context, index) {
            if (hasHeader && index == 0) {
              return const VocabularyWordTableHeader(
                key: ValueKey('vocab-table-header'),
              );
            }
            final itemIndex = index - headerOffset;
            return VocabularyWordRow(
              key: ValueKey<String>('vocab-${visible[itemIndex].id}'),
              item: visible[itemIndex],
              compact: compact,
              first: compact && itemIndex == 0,
              last: itemIndex == visible.length - 1,
              now: now,
            );
          },
        ),
      ),
    );
  }
}
