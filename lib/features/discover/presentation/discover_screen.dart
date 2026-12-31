/// Discover: channel-filtered RSS video feed.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:enjoy_player/core/layout/enjoy_page_kind.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/editorial_header.dart';
import 'package:enjoy_player/core/theme/widgets/empty_state.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_page.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_refresh_indicator.dart';
import 'package:enjoy_player/core/theme/widgets/error_state.dart';
import 'package:enjoy_player/core/theme/widgets/media_card.dart';
import 'package:enjoy_player/core/theme/widgets/skeleton.dart';
import 'package:enjoy_player/core/utils/sliver_key_index.dart';
import 'package:enjoy_player/core/window/desktop_window.dart';
import 'package:enjoy_player/features/discover/application/discover_feed_join.dart';
import 'package:enjoy_player/features/discover/application/discover_providers.dart';
import 'package:enjoy_player/features/discover/presentation/discover_age_label.dart';
import 'package:enjoy_player/features/discover/presentation/discover_channel_filter_strip.dart';
import 'package:enjoy_player/features/discover/presentation/discover_feed_tile.dart';
import 'package:enjoy_player/features/discover/presentation/discover_manage_channels.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

const _discoverFeedKeyPrefix = 'discover-feed-';

enum _DiscoverSubsStatus { loading, error, empty, ready }

class DiscoverScreen extends ConsumerWidget {
  const DiscoverScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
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
      body: (context, metrics) {
        final inset = metrics.horizontalInset;
        final skeletonPad = math.max(0.0, inset - t.space16);
        return EnjoyRefreshIndicator(
          onRefresh: onRefresh,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: EditorialHeader(
                  metrics: metrics,
                  widthMode: EditorialHeaderWidthMode.browse,
                  overline: l10n.discoverOverline,
                  title: l10n.discoverTitle,
                  trailing: _DiscoverHeaderTrailing(
                    paneWidth: metrics.paneWidth,
                    onRefresh: onRefresh,
                  ),
                ),
              ),
              _DiscoverRefreshProgressSliver(inset: inset),
              SliverToBoxAdapter(
                child: DiscoverChannelFilterStrip(inset: inset),
              ),
              switch (subsStatus) {
                _DiscoverSubsStatus.loading => SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: skeletonPad),
                    child: const SkeletonMediaGrid(),
                  ),
                ),
                _DiscoverSubsStatus.error => SliverFillRemaining(
                  hasScrollBody: false,
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: inset),
                    child: ErrorState(
                      message: l10n.discoverSubscriptionsLoadFailed,
                      onRetry: () =>
                          ref.invalidate(discoverSubscriptionsProvider),
                    ),
                  ),
                ),
                _DiscoverSubsStatus.empty => SliverFillRemaining(
                  hasScrollBody: false,
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: inset),
                    child: EmptyState(
                      title: l10n.discoverFeedEmptyTitle,
                      subtitle: l10n.discoverNoSubscriptionsHint,
                      action: () =>
                          unawaited(showDiscoverManageChannels(context, ref)),
                      actionLabel: l10n.discoverManageChannels,
                    ),
                  ),
                ),
                _DiscoverSubsStatus.ready => _DiscoverFeedSliver(
                  onRefresh: onRefresh,
                  inset: inset,
                ),
              },
            ],
          ),
        );
      },
    );
  }
}

class _DiscoverHeaderTrailing extends ConsumerWidget {
  const _DiscoverHeaderTrailing({
    required this.paneWidth,
    required this.onRefresh,
  });

  final double paneWidth;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final refreshing = ref.watch(discoverRefreshStateProvider);
    final compact = paneWidth < t.breakpointCompact;
    final buttonSize = compact ? t.iconButtonSizePhone : t.iconButtonSize;
    final showLabeledManage = isDesktop && !compact;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (refreshing)
          SizedBox(
            key: const ValueKey('discover-refresh-spinner'),
            width: buttonSize,
            height: buttonSize,
            child: Center(child: LoadingIcon(size: 18, color: t.brandInk)),
          )
        else
          EnjoyIconButton(
            icon: EnjoyIcons.refresh,
            size: buttonSize,
            tooltip: l10n.lookupRefresh,
            onPressed: () => unawaited(onRefresh()),
          ),
        SizedBox(width: t.space8),
        if (showLabeledManage)
          EnjoyButton.secondary(
            onPressed: () =>
                unawaited(showDiscoverManageChannels(context, ref)),
            child: Text(l10n.discoverManageChannels),
          )
        else
          EnjoyIconButton(
            key: const ValueKey('discover-manage-channels-icon'),
            icon: EnjoyIcons.tune,
            size: buttonSize,
            tooltip: l10n.discoverManageChannels,
            onPressed: () =>
                unawaited(showDiscoverManageChannels(context, ref)),
          ),
      ],
    );
  }
}

class _DiscoverRefreshProgressSliver extends ConsumerWidget {
  const _DiscoverRefreshProgressSliver({required this.inset});

  final double inset;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = EnjoyThemeTokens.of(context);
    final refreshing = ref.watch(discoverRefreshStateProvider);
    if (!refreshing) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }
    return SliverToBoxAdapter(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: inset),
        child: LinearProgressIndicator(
          minHeight: 2,
          color: t.original,
          backgroundColor: t.sunk,
        ),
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
  final subs = ref.read(discoverSubscriptionsProvider).value ?? const [];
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
    final skeletonPad = math.max(0.0, inset - t.space16);

    return feedAsync.when(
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
        var newest = entries.first.entry.publishedAt;
        for (var i = 1; i < entries.length; i++) {
          final publishedAt = entries[i].entry.publishedAt;
          if (publishedAt.isAfter(newest)) newest = publishedAt;
        }
        final textScaler = MediaQuery.textScalerOf(context);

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
                          color: t.ink,
                          height: 1.2,
                        ),
                      ),
                    ),
                    SizedBox(width: t.space12),
                    Text(
                      l10n.discoverUpdatedAgo(
                        discoverAgeLabel(
                          l10n,
                          Localizations.localeOf(context).toString(),
                          newest,
                        ),
                      ),
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(fontSize: 12.5, color: t.ink3),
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

                  return SliverGrid(
                    gridDelegate: discoverFeedGridDelegate(
                      crossAxisExtent: constraints.crossAxisExtent,
                      textScaler: textScaler,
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
