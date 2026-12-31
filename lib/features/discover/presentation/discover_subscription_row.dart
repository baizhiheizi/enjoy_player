/// Single row in the Discover subscriptions management list.
library;

import 'dart:async';

import 'package:enjoy_player/core/interaction/enjoy_tappable.dart';
import 'package:enjoy_player/core/interaction/haptics.dart';
import 'package:enjoy_player/core/routing/route_paths.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:enjoy_player/core/utils/remote_thumbnail_url.dart';
import 'package:enjoy_player/features/discover/application/discover_providers.dart';
import 'package:enjoy_player/features/discover/domain/discover_channel.dart';
import 'package:enjoy_player/features/discover/presentation/discover_channel_avatar.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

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
            child: Text(
              channel.displayName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: tt.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
                color: t.ink,
              ),
            ),
          ),
          SizedBox(width: t.space8),
          EnjoyButton.ghost(
            size: EnjoyButtonSize.small,
            onPressed: onUnsubscribe,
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
      child: EnjoyCard(
        color: t.paper,
        radius: t.radiusLg,
        elevated: false,
        clip: true,
        child: row,
      ),
    );
  }
}
