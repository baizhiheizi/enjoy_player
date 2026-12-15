/// Discover: channel-filtered RSS video feed.
library;

import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:enjoy_player/core/layout/enjoy_page_kind.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/riverpod/async_value_x.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/media_card.dart';
import 'package:enjoy_player/core/theme/widgets/editorial_header.dart';
import 'package:enjoy_player/core/theme/widgets/empty_state.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_page.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_refresh_indicator.dart';
import 'package:enjoy_player/core/theme/widgets/skeleton.dart';
import 'package:enjoy_player/core/utils/sliver_key_index.dart';
import 'package:enjoy_player/core/window/desktop_window.dart';
import 'package:enjoy_player/features/discover/application/discover_providers.dart';
import 'package:enjoy_player/features/discover/application/discover_feed_join.dart';
import 'package:enjoy_player/features/discover/presentation/discover_age_label.dart';
import 'package:enjoy_player/features/discover/presentation/discover_channel_filter_strip.dart';
import 'package:enjoy_player/features/discover/presentation/discover_feed_tile.dart';
import 'package:enjoy_player/features/discover/presentation/discover_manage_channels.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

const _discoverFeedKeyPrefix = 'discover-feed-';

enum _DiscoverSubsStatus { loading, error, empty, ready }

class DiscoverScreen extends ConsumerWidget {
  const DiscoverScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final subsStatus = ref.watch(
      discoverSubscriptionsProvider.select(
        (s) => s.when(
          data: (subs) => subs.isEmpty
              ? _DiscoverSubsStatus.empty
              : _DiscoverSubsStatus.ready,
          loading: () => _DiscoverSubsStatus.loading,
          error: (_, _) => _DiscoverSubsStatus.error,
        ),
      ),
    );

    Future<void> onRefresh() async {
      final result = await ref
          .read(discoverRefreshStateProvider.notifier)
          .refresh(force: true);
      if (!context.mounted) return;
      if (result.hasFailures) {
        _showPartialFailure(context, ref, result.failedChannelIds);
      }
    }

    return EnjoyPage(
      kind: EnjoyPageKind.browse,
      body: (context, metrics) => EnjoyRefreshIndicator(
        onRefresh: onRefresh,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: EditorialHeader(
                widthMode: EditorialHeaderWidthMode.browse,
                overline: l10n.discoverOverline,
                title: l10n.discoverTitle,
                trailing: _DiscoverHeaderTrailing(onRefresh: onRefresh),
              ),
            ),
            _DiscoverRefreshProgressSliver(gutter: metrics.gutter),
            const SliverToBoxAdapter(child: DiscoverChannelFilterStrip()),
            switch (subsStatus) {
              _DiscoverSubsStatus.loading => SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: metrics.gutter),
                  child: const SkeletonMediaList(itemCount: 5),
                ),
              ),
              _DiscoverSubsStatus.error => SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.all(metrics.gutter),
                  child: Text(l10n.discoverSubscriptionsLoadFailed),
                ),
              ),
              _DiscoverSubsStatus.empty => SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyState(
                  title: l10n.discoverFeedEmptyTitle,
                  subtitle: l10n.discoverNoSubscriptionsHint,
                  action: () =>
                      unawaited(showDiscoverManageChannels(context, ref)),
                  actionLabel: l10n.discoverManageChannels,
                ),
              ),
              _DiscoverSubsStatus.ready => _DiscoverFeedSliver(
                onRefresh: onRefresh,
                inset: metrics.horizontalInset,
              ),
            },
          ],
        ),
      ),
    );
  }
}

class _DiscoverHeaderTrailing extends ConsumerWidget {
  const _DiscoverHeaderTrailing({required this.onRefresh});

  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    final refreshing = ref.watch(discoverRefreshStateProvider);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (refreshing)
          SizedBox(
            width: 36,
            height: 36,
            child: Center(child: LoadingIcon(size: 18, color: cs.primary)),
          )
        else
          EnjoyIconButton(
            icon: EnjoyIcons.refresh,
            tooltip: l10n.lookupRefresh,
            onPressed: () => unawaited(onRefresh()),
          ),
        if (isDesktop) ...[
          const SizedBox(width: 8),
          EnjoyButton.secondary(
            onPressed: () =>
                unawaited(showDiscoverManageChannels(context, ref)),
            child: Text(l10n.discoverManageChannels),
          ),
        ],
      ],
    );
  }
}

class _DiscoverRefreshProgressSliver extends ConsumerWidget {
  const _DiscoverRefreshProgressSliver({required this.gutter});

  final double gutter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final refreshing = ref.watch(discoverRefreshStateProvider);
    if (!refreshing) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }
    return SliverToBoxAdapter(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: gutter),
        child: const LinearProgressIndicator(minHeight: 2),
      ),
    );
  }
}

void _showPartialFailure(
  BuildContext context,
  WidgetRef ref,
  List<String> failedChannelIds,
) {
  final l10n = AppLocalizations.of(context)!;
  final subs = ref.read(discoverSubscriptionsProvider).valueOrNull ?? const [];
  String label(String id) {
    for (final s in subs) {
      if (s.channelId == id) return s.displayName;
    }
    return id;
  }

  final names = failedChannelIds.map(label).toList(growable: false);
  if (names.length == 1) {
    AppNotice.error(context, l10n.discoverRefreshSingleFailed(names.first));
    return;
  }
  AppNotice.error(
    context,
    l10n.discoverRefreshPartialFailedDetail(names.length, names.join(', ')),
  );
}

class _DiscoverFeedSliver extends ConsumerWidget {
  const _DiscoverFeedSliver({required this.onRefresh, required this.inset});

  final Future<void> Function() onRefresh;
  final double inset;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final selectedChannelId = ref.watch(discoverSelectedChannelProvider);
    final feedAsync = selectedChannelId == null
        ? ref.watch(discoverFeedItemsProvider)
        : ref.watch(discoverChannelFeedItemsProvider(selectedChannelId));

    return feedAsync.when(
      loading: () => SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: inset),
          child: const SkeletonMediaList(itemCount: 5),
        ),
      ),
      error: (_, _) => SliverToBoxAdapter(
        child: EmptyState(
          title: l10n.discoverFeedErrorTitle,
          subtitle: l10n.discoverFeedErrorHint,
          action: () => unawaited(onRefresh()),
          actionLabel: l10n.discoverRetry,
        ),
      ),
      data: (entries) {
        if (entries.isEmpty) {
          return SliverToBoxAdapter(
            child: EmptyState(
              title: l10n.discoverFeedEmptyTitle,
              subtitle: l10n.discoverFeedEmptyHint,
              action: () => unawaited(onRefresh()),
              actionLabel: l10n.discoverRetry,
            ),
          );
        }
        var newest = entries.first.entry.publishedAt;
        for (var i = 1; i < entries.length; i++) {
          final publishedAt = entries[i].entry.publishedAt;
          if (publishedAt.isAfter(newest)) newest = publishedAt;
        }

        return SliverMainAxisGroup(
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(inset, 22, inset, 0),
              sliver: SliverToBoxAdapter(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Text(
                        l10n.discoverRecentUploads,
                        style: enjoyDisplayStyle(
                          context,
                          size: 24,
                          color: Theme.of(context).colorScheme.onSurface,
                          height: 1.2,
                        ),
                      ),
                    ),
                    Text(
                      l10n.discoverUpdatedAgo(
                        discoverAgeLabel(
                          l10n,
                          Localizations.localeOf(context).toString(),
                          newest,
                        ),
                      ),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontSize: 12.5,
                        color: t.ink3,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(inset, 18, inset, t.space32),
              sliver: SliverLayoutBuilder(
                builder: (context, constraints) {
                  if (constraints.crossAxisExtent < 320) {
                    return SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          if (index.isOdd) return const SizedBox(height: 28);
                          final itemIndex = index ~/ 2;
                          final item = entries[itemIndex];
                          return KeyedSubtree(
                            key: ValueKey<String>(
                              '$_discoverFeedKeyPrefix${item.entry.videoId}',
                            ),
                            child: DiscoverFeedTile.fromItem(item),
                          );
                        },
                        childCount: entries.isEmpty
                            ? 0
                            : entries.length * 2 - 1,
                        findChildIndexCallback:
                            sliverPrefixedIdLookup<DiscoverFeedItem>(
                              items: entries,
                              prefix: _discoverFeedKeyPrefix,
                              idOf: (e) => e.entry.videoId,
                              indexMapper: (itemIndex) => itemIndex * 2,
                            ),
                      ),
                    );
                  }

                  final crossAxisSpacing = 22.0;
                  final crossAxisCount =
                      ((constraints.crossAxisExtent + crossAxisSpacing) /
                              (250 + crossAxisSpacing))
                          .floor()
                          .clamp(1, 6);
                  final tileWidth =
                      (constraints.crossAxisExtent -
                          crossAxisSpacing * (crossAxisCount - 1)) /
                      crossAxisCount;
                  return SliverGrid(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: crossAxisCount,
                      mainAxisSpacing: 28,
                      crossAxisSpacing: crossAxisSpacing,
                      childAspectRatio: mediaCardTileGridAspectRatioForWidth(
                        tileWidth,
                        metaHeight: discoverFeedTileMetaHeight,
                      ),
                    ),
                    delegate: mediaCardKeyedDelegate(
                      items: entries,
                      keyPrefix: _discoverFeedKeyPrefix,
                      idOf: (item) => item.entry.videoId,
                      tileBuilder: (context, item) =>
                          DiscoverFeedTile.fromItem(item),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

/// `3h ago` / `2d ago` compact feed age, for the Updated caption.
