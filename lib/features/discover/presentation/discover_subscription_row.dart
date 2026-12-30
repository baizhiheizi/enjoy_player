/// Single row in the Discover subscriptions management list.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:enjoy_player/core/interaction/enjoy_tappable.dart';
import 'package:enjoy_player/core/interaction/haptics.dart';
import 'package:enjoy_player/core/routing/route_paths.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/utils/remote_thumbnail_url.dart';
import 'package:enjoy_player/features/discover/application/discover_providers.dart';
import 'package:enjoy_player/features/discover/domain/discover_channel.dart';
import 'package:enjoy_player/features/discover/presentation/discover_channel_avatar.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

class DiscoverSubscriptionRow extends ConsumerWidget {
  const DiscoverSubscriptionRow({
    required this.channel,
    required this.onUnsubscribe,
    this.navigateToFeed = true,
    this.embeddedInList = false,
    super.key,
  });

  static const avatarSize = 40.0;

  final DiscoverChannel channel;
  final VoidCallback onUnsubscribe;
  final bool navigateToFeed;
  final bool embeddedInList;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final avatarAsync = ref.watch(
      recommendedChannelAvatarProvider(channel.channelId),
    );
    final avatarUrl = remoteThumbnailForCard(
      avatarAsync.value ?? channel.thumbnailUrl,
    );

    final row = Padding(
      padding: EdgeInsets.symmetric(horizontal: t.space16, vertical: t.space12),
      child: Row(
        children: [
          DiscoverChannelAvatar(
            url: avatarUrl,
            displayName: channel.displayName,
            seed: channel.channelId,
            size: DiscoverSubscriptionRow.avatarSize,
          ),
          SizedBox(width: t.space12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  channel.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
          SizedBox(width: t.space8),
          TextButton(
            onPressed: () {
              Haptics.selection(context);
              onUnsubscribe();
            },
            style: TextButton.styleFrom(
              foregroundColor: cs.onSurfaceVariant,
              padding: EdgeInsets.symmetric(horizontal: t.space12),
              minimumSize: const Size(0, 36),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              textStyle: tt.labelMedium,
            ),
            child: Text(l10n.discoverUnsubscribeAction),
          ),
        ],
      ),
    );

    if (embeddedInList) {
      return row;
    }

    return EnjoyTappableSurface(
      borderRadius: BorderRadius.circular(t.radiusLg),
      onTap: navigateToFeed
          ? () {
              Haptics.selection(context);
              unawaited(
                context.push(AppRoutes.discoverChannel(channel.channelId)),
              );
            }
          : null,
      child: ClipRSuperellipse(
        borderRadius: BorderRadius.circular(t.radiusLg),
        child: ColoredBox(color: cs.surfaceContainerLow, child: row),
      ),
    );
  }
}
