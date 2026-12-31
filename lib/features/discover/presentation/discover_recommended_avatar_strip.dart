/// Horizontal strip of recommended channels (tap to subscribe).
library;

import 'dart:async';

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/interaction/haptics.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/utils/remote_thumbnail_url.dart';
import 'package:enjoy_player/features/discover/application/discover_providers.dart';
import 'package:enjoy_player/features/discover/domain/recommended_channel.dart';
import 'package:enjoy_player/features/discover/presentation/discover_actions.dart';
import 'package:enjoy_player/features/discover/presentation/discover_channel_avatar.dart';
import 'package:enjoy_player/features/discover/presentation/discover_horizontal_strip.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class DiscoverRecommendedAvatarStrip extends ConsumerWidget {
  const DiscoverRecommendedAvatarStrip({
    required this.recommended,
    required this.subscribedChannelIds,
    super.key,
  });

  static const avatarSize = 56.0;
  static const rowHeight = 96.0;
  static const itemWidth = 76.0;

  final List<RecommendedChannel> recommended;
  final Set<String> subscribedChannelIds;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;

    final available = recommended
        .where((c) => !subscribedChannelIds.contains(c.channelId))
        .toList(growable: false);

    if (available.isEmpty) {
      return Padding(
        padding: EdgeInsets.symmetric(vertical: t.space8),
        child: Text(
          l10n.discoverRecommendedAllSubscribed,
          style: tt.bodySmall?.copyWith(color: t.ink2),
        ),
      );
    }

    return DiscoverHorizontalStrip(
      height: rowHeight,
      padding: const EdgeInsets.only(top: 2),
      itemCount: available.length,
      separatorBuilder: (_, _) => SizedBox(width: t.space12),
      itemBuilder: (itemContext, index) {
        final channel = available[index];
        return _RecommendedAvatarTile(
          channel: channel,
          onTap: () {
            Haptics.selection(itemContext);
            unawaited(subscribeRecommendedChannel(context, ref, channel));
          },
        );
      },
    );
  }
}

class _RecommendedAvatarTile extends ConsumerWidget {
  const _RecommendedAvatarTile({required this.channel, required this.onTap});

  final RecommendedChannel channel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final avatarAsync = ref.watch(
      recommendedChannelAvatarProvider(channel.channelId),
    );
    final avatarUrl = remoteThumbnailForCard(
      avatarAsync.value ?? channel.thumbnailUrl,
    );

    return EnjoyPressable(
      onTap: onTap,
      haptic: false,
      pressedScale: 0.95,
      borderRadius: BorderRadius.circular(t.radiusControl),
      semanticsLabel: channel.name,
      child: SizedBox(
        width: DiscoverRecommendedAvatarStrip.itemWidth,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: DiscoverRecommendedAvatarStrip.avatarSize,
              height: DiscoverRecommendedAvatarStrip.avatarSize,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  DiscoverChannelAvatar(
                    url: avatarUrl,
                    displayName: channel.name,
                    seed: channel.channelId,
                    size: DiscoverRecommendedAvatarStrip.avatarSize,
                  ),
                  PositionedDirectional(
                    end: -1,
                    bottom: -1,
                    child: Container(
                      width: 20,
                      height: 20,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: t.brandInk,
                        shape: BoxShape.circle,
                        border: Border.all(color: t.raised, width: 2),
                      ),
                      child: Icon(
                        EnjoyIcons.add,
                        size: 12,
                        color: cs.onPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Text(
              channel.name,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: tt.bodySmall?.copyWith(
                fontSize: 11.5,
                height: 1.2,
                color: t.ink2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
