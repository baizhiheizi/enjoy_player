/// Single-channel cached feed from Discover subscriptions.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:enjoy_player/core/layout/enjoy_page_kind.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/empty_state.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_page.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_refresh_indicator.dart';
import 'package:enjoy_player/core/theme/widgets/media_card.dart';
import 'package:enjoy_player/core/theme/widgets/skeleton.dart';
import 'package:enjoy_player/core/utils/sliver_key_index.dart';
import 'package:enjoy_player/features/discover/application/discover_feed_join.dart';
import 'package:enjoy_player/features/discover/application/discover_providers.dart';
import 'package:enjoy_player/features/discover/presentation/discover_feed_tile.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

const _channelFeedKeyPrefix = 'channel-feed-';

class ChannelFeedScreen extends ConsumerWidget {
  const ChannelFeedScreen({required this.channelId, super.key});

  final String channelId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final feedAsync = ref.watch(discoverChannelFeedItemsProvider(channelId));
    final channelName = ref.watch(
      discoverSubscriptionsProvider.select(
        (asyncSubs) => asyncSubs.maybeWhen(
          data: (subs) {
            for (final s in subs) {
              if (s.channelId == channelId) return s.displayName;
            }
            return channelId;
          },
          orElse: () => channelId,
        ),
      ),
    );

    Future<void> onRefresh() async {
      await ref
          .read(discoverRefreshStateProvider.notifier)
          .refresh(force: true);
    }

    return EnjoyPage(
      kind: EnjoyPageKind.browse,
      title: channelName,
      showBack: true,
      actions: [
        Padding(
          padding: const EdgeInsetsDirectional.only(end: 8),
          child: EnjoyIconButton(
            icon: EnjoyIcons.bellOff,
            variant: EnjoyButtonVariant.ghost,
            tooltip: l10n.discoverUnsubscribeAction,
            onPressed: () =>
                unawaited(_confirmUnsubscribe(context, ref, l10n, channelName)),
          ),
        ),
      ],
      body: (context, metrics) {
        final inset = metrics.horizontalInset;
        final skeletonPad = math.max(0.0, inset - t.space16);
        final textScaler = MediaQuery.textScalerOf(context);

        return EnjoyRefreshIndicator(
          onRefresh: onRefresh,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              feedAsync.when(
                loading: () => SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: skeletonPad),
                    child: const SkeletonMediaGrid(),
                  ),
                ),
                error: (_, _) => SliverFillRemaining(
                  hasScrollBody: false,
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: inset),
                    child: EmptyState(
                      title: l10n.discoverFeedErrorTitle,
                      subtitle: l10n.discoverFeedErrorHint,
                      action: () => unawaited(onRefresh()),
                      actionLabel: l10n.discoverRetry,
                    ),
                  ),
                ),
                data: (entries) {
                  if (entries.isEmpty) {
                    return SliverFillRemaining(
                      hasScrollBody: false,
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: inset),
                        child: EmptyState(
                          title: l10n.discoverFeedEmptyTitle,
                          subtitle: l10n.discoverFeedEmptyHint,
                          action: () => unawaited(onRefresh()),
                          actionLabel: l10n.discoverRetry,
                        ),
                      ),
                    );
                  }
                  return SliverPadding(
                    padding: EdgeInsets.fromLTRB(
                      inset,
                      t.space16,
                      inset,
                      t.space32,
                    ),
                    sliver: SliverLayoutBuilder(
                      builder: (context, constraints) {
                        if (constraints.crossAxisExtent < 320) {
                          return SliverList(
                            delegate: SliverChildBuilderDelegate(
                              (context, index) {
                                if (index.isOdd) {
                                  return const SizedBox(height: 28);
                                }
                                final item = entries[index ~/ 2];
                                return KeyedSubtree(
                                  key: ValueKey<String>(
                                    '$_channelFeedKeyPrefix${item.entry.videoId}',
                                  ),
                                  child: DiscoverFeedTile.fromItem(item),
                                );
                              },
                              childCount: entries.length * 2 - 1,
                              findChildIndexCallback:
                                  sliverPrefixedIdLookup<DiscoverFeedItem>(
                                    items: entries,
                                    prefix: _channelFeedKeyPrefix,
                                    idOf: (item) => item.entry.videoId,
                                    indexMapper: (itemIndex) => itemIndex * 2,
                                  ),
                            ),
                          );
                        }

                        return SliverGrid(
                          gridDelegate: discoverFeedGridDelegate(
                            crossAxisExtent: constraints.crossAxisExtent,
                            textScaler: textScaler,
                          ),
                          delegate: mediaCardKeyedDelegate(
                            items: entries,
                            keyPrefix: _channelFeedKeyPrefix,
                            idOf: (item) => item.entry.videoId,
                            tileBuilder: (context, item) =>
                                DiscoverFeedTile.fromItem(item),
                          ),
                        );
                      },
                    ),
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _confirmUnsubscribe(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    String channelName,
  ) async {
    final confirmed = await showEnjoyConfirmDialog(
      context: context,
      title: l10n.discoverUnsubscribeAction,
      message: l10n.discoverUnsubscribeConfirmMessage(channelName),
      confirmLabel: l10n.discoverUnsubscribeAction,
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    await ref.read(discoverRepositoryProvider).unsubscribe(channelId);
    if (!context.mounted) return;
    AppNotice.success(context, l10n.discoverUnsubscribed);
    if (context.canPop()) context.pop();
  }
}
