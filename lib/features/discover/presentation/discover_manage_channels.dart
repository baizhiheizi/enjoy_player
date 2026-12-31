/// Manage Discover subscriptions and browse recommended channels.
library;

import 'dart:async';

import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_segmented_control.dart';
import 'package:enjoy_player/core/theme/widgets/sheet_header.dart';
import 'package:enjoy_player/core/theme/widgets/skeleton.dart';
import 'package:enjoy_player/features/discover/application/discover_providers.dart';
import 'package:enjoy_player/features/discover/presentation/discover_actions.dart';
import 'package:enjoy_player/features/discover/presentation/discover_recommended_avatar_strip.dart';
import 'package:enjoy_player/features/discover/presentation/discover_subscribe_sheet.dart';
import 'package:enjoy_player/features/discover/presentation/discover_subscription_row.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

enum DiscoverManageChannelsPresentation { sheet, dialog }

Future<void> showDiscoverManageChannels(BuildContext context, WidgetRef ref) {
  return showEnjoyAdaptiveSheet<void>(
    context: context,
    builder: (ctx) {
      final compact =
          MediaQuery.sizeOf(ctx).width <
          EnjoyThemeTokens.of(ctx).breakpointCompact;
      return DiscoverManageChannelsView(
        presentation: compact
            ? DiscoverManageChannelsPresentation.sheet
            : DiscoverManageChannelsPresentation.dialog,
      );
    },
  );
}

class DiscoverManageChannelsView extends ConsumerWidget {
  const DiscoverManageChannelsView({required this.presentation, super.key});

  final DiscoverManageChannelsPresentation presentation;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final recommendedAsync = ref.watch(filteredRecommendedChannelsProvider);
    final subscriptionsAsync = ref.watch(discoverSubscriptionsProvider);
    final showAllLanguages = ref.watch(
      discoverRecommendedShowAllLanguagesProvider,
    );
    final isDialog = presentation == DiscoverManageChannelsPresentation.dialog;
    final bottomInset = isDialog ? 0.0 : MediaQuery.paddingOf(context).bottom;

    final subscriptionsWidget = subscriptionsAsync.when<Widget>(
      loading: () =>
          const SliverToBoxAdapter(child: SkeletonMediaList(itemCount: 2)),
      error: (_, _) => SliverToBoxAdapter(
        child: Text(
          l10n.discoverSubscriptionsLoadFailed,
          style: tt.bodyMedium?.copyWith(color: t.ink2),
        ),
      ),
      data: (subs) {
        if (subs.isEmpty) {
          return SliverToBoxAdapter(
            child: Text(
              l10n.discoverNoSubscriptionsHint,
              style: tt.bodyMedium?.copyWith(color: t.ink2),
            ),
          );
        }
        return SliverToBoxAdapter(
          child: EnjoyCard(
            color: t.paper,
            radius: t.radiusLg,
            elevated: false,
            clip: true,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < subs.length; i++) ...[
                  if (i > 0)
                    Divider(
                      height: 1,
                      thickness: 1,
                      indent:
                          t.space16 +
                          DiscoverSubscriptionRow.avatarSize +
                          t.space12,
                      endIndent: t.space16,
                      color: t.line,
                    ),
                  KeyedSubtree(
                    key: ValueKey<String>('discover-sub-${subs[i].channelId}'),
                    child: DiscoverSubscriptionRow(
                      channel: subs[i],
                      navigateToFeed: false,
                      embeddedInList: true,
                      onUnsubscribe: () => unawaited(
                        unsubscribeDiscoverChannel(
                          context,
                          ref,
                          subs[i].channelId,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );

    final scrollBody = CustomScrollView(
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(
            t.space24,
            t.space8,
            t.space24,
            t.space24 + bottomInset,
          ),
          sliver: SliverMainAxisGroup(
            slivers: [
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l10n.discoverRecommendedHeading,
                      style: tt.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: t.ink,
                      ),
                    ),
                    SizedBox(height: t.space12),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: EnjoySegmentedControl<bool>(
                        key: const ValueKey('discover-language-segmented'),
                        compact: true,
                        value: showAllLanguages,
                        segments: [
                          EnjoySegment<bool>(
                            value: false,
                            label: l10n.discoverLanguageFilterLabel,
                          ),
                          EnjoySegment<bool>(
                            value: true,
                            label: l10n.discoverLanguageFilterAll,
                          ),
                        ],
                        onChanged: (showAll) => ref
                            .read(
                              discoverRecommendedShowAllLanguagesProvider
                                  .notifier,
                            )
                            .setShowAll(showAll),
                      ),
                    ),
                    SizedBox(height: t.space12),
                    recommendedAsync.when(
                      loading: () => const SizedBox(
                        height: DiscoverRecommendedAvatarStrip.rowHeight,
                        child: Center(child: LoadingIcon(size: 22)),
                      ),
                      error: (_, _) => Text(
                        l10n.discoverRecommendedLoadFailed,
                        style: tt.bodyMedium?.copyWith(color: t.ink2),
                      ),
                      data: (recommended) => subscriptionsAsync.when(
                        loading: () => const SizedBox(
                          height: DiscoverRecommendedAvatarStrip.rowHeight,
                          child: Center(child: LoadingIcon(size: 22)),
                        ),
                        error: (_, _) => const SizedBox.shrink(),
                        data: (subs) => DiscoverRecommendedAvatarStrip(
                          recommended: recommended,
                          subscribedChannelIds: subs
                              .map((s) => s.channelId)
                              .toSet(),
                        ),
                      ),
                    ),
                    SizedBox(height: t.space20),
                    EnjoyButton.secondary(
                      icon: EnjoyIcons.addLink,
                      expand: true,
                      onPressed: () =>
                          unawaited(showDiscoverSubscribeSheet(context)),
                      child: Text(l10n.discoverSubscribeAction),
                    ),
                    SizedBox(height: t.space24),
                    Text(
                      l10n.discoverYourChannelsHeading,
                      style: tt.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: t.ink,
                      ),
                    ),
                    SizedBox(height: t.space12),
                  ],
                ),
              ),
              subscriptionsWidget,
            ],
          ),
        ),
      ],
    );

    if (isDialog) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(
              t.space24,
              t.space20,
              t.space16,
              t.space8,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.discoverManageChannels,
                    style: enjoyDisplayStyle(context, size: 22, color: t.ink),
                  ),
                ),
                EnjoyIconButton(
                  icon: EnjoyIcons.close,
                  variant: EnjoyButtonVariant.ghost,
                  size: 36,
                  tooltip: MaterialLocalizations.of(context).closeButtonLabel,
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          Expanded(child: scrollBody),
        ],
      );
    }

    final sheetHeight = MediaQuery.sizeOf(context).height * 0.88;
    return SizedBox(
      height: sheetHeight,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetHeader(
            title: l10n.discoverManageChannels,
            style: SheetHeaderStyle.large,
          ),
          Expanded(child: scrollBody),
        ],
      ),
    );
  }
}
