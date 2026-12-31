/// YouTube-style Discover feed video card with add / play actions.
library;

import 'dart:async';

import 'package:enjoy_player/core/ids/enjoy_ids.dart';
import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/routing/player_navigation.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/media_card.dart';
import 'package:enjoy_player/core/theme/widgets/media_card/overlay_colors.dart';
import 'package:enjoy_player/core/utils/remote_thumbnail_url.dart';
import 'package:enjoy_player/core/utils/time_format.dart';
import 'package:enjoy_player/features/discover/application/discover_feed_join.dart';
import 'package:enjoy_player/features/discover/application/discover_providers.dart';
import 'package:enjoy_player/features/discover/domain/feed_entry.dart';
import 'package:enjoy_player/features/discover/presentation/discover_age_label.dart';
import 'package:enjoy_player/features/discover/presentation/discover_channel_avatar.dart';
import 'package:enjoy_player/features/player/application/youtube_warm.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Meta budget for the feed tile's channel-avatar row (two-line title plus
/// channel name · relative age). Add-to-library lives on the top-right artwork
/// glass pill so every tile shares one clean meta height.
const double discoverFeedTileMetaHeight = 80;

/// Grid width÷height for a feed-tile column of [tileWidth], sized from
/// [discoverFeedTileMetaHeight] and scaled by [textScaler].
double discoverFeedTileGridAspectRatioForWidth(
  double tileWidth, {
  TextScaler textScaler = TextScaler.noScaling,
}) {
  return mediaCardTileGridAspectRatioForWidth(
    tileWidth,
    metaHeight: discoverFeedTileMetaHeight,
    textScaler: textScaler,
  );
}

/// Shared responsive grid delegate for [DiscoverScreen] and [ChannelFeedScreen].
SliverGridDelegate discoverFeedGridDelegate({
  required double crossAxisExtent,
  required TextScaler textScaler,
  double minTileWidth = 250,
  double crossAxisSpacing = 22,
  double mainAxisSpacing = 28,
  int maxCrossAxisCount = 6,
}) {
  final crossAxisCount =
      ((crossAxisExtent + crossAxisSpacing) / (minTileWidth + crossAxisSpacing))
          .floor()
          .clamp(1, maxCrossAxisCount);
  final tileWidth =
      (crossAxisExtent - crossAxisSpacing * (crossAxisCount - 1)) /
      crossAxisCount;
  return SliverGridDelegateWithFixedCrossAxisCount(
    crossAxisCount: crossAxisCount,
    mainAxisSpacing: mainAxisSpacing,
    crossAxisSpacing: crossAxisSpacing,
    childAspectRatio: discoverFeedTileGridAspectRatioForWidth(
      tileWidth,
      textScaler: textScaler,
    ),
  );
}

/// Discover feed entry: shared poster artwork ([MediaCardTile]) plus channel
/// avatar, two-line title, split channel · age metadata, and a top-right
/// artwork glass pill to add to library or indicate library membership.
class DiscoverFeedTile extends ConsumerStatefulWidget {
  const DiscoverFeedTile({
    required this.entry,
    required this.inLibrary,
    required this.channelName,
    required this.channelAvatarUrl,
    super.key,
  });

  factory DiscoverFeedTile.fromItem(DiscoverFeedItem item) => DiscoverFeedTile(
    entry: item.entry,
    inLibrary: item.inLibrary,
    channelName: item.channelName,
    channelAvatarUrl: item.channelAvatarUrl,
  );

  final FeedEntry entry;
  final bool inLibrary;
  final String channelName;
  final String? channelAvatarUrl;

  @override
  ConsumerState<DiscoverFeedTile> createState() => _DiscoverFeedTileState();
}

class _DiscoverFeedTileState extends ConsumerState<DiscoverFeedTile> {
  bool _adding = false;

  Future<bool> _addToLibrary() async {
    if (_adding) return widget.inLibrary;
    setState(() => _adding = true);
    final l10n = AppLocalizations.of(context)!;
    try {
      await addDiscoverFeedEntryToLibrary(ref, widget.entry);
      if (!mounted) return false;
      AppNotice.success(context, l10n.discoverAddedToLibrary);
      return true;
    } catch (_) {
      if (mounted) {
        AppNotice.error(context, l10n.discoverAddFailed);
      }
      return false;
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

  Future<void> _play() async {
    var inLib = widget.inLibrary;
    if (!inLib) {
      inLib = await _addToLibrary();
    }
    if (!inLib || !mounted) return;
    final mediaId = enjoyVideoId(
      provider: 'youtube',
      vid: widget.entry.videoId,
    );
    warmYoutubeSurfaceIfNeeded(ref, provider: 'youtube');
    openPlayerRoute(context, mediaId);
  }

  String? _durationLabel(FeedEntry entry) {
    final seconds = entry.durationSeconds;
    if (seconds == null || seconds <= 0) return null;
    return formatDurationHmsSeconds(seconds);
  }

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context)!;
    final entry = widget.entry;
    final thumb = remoteThumbnailForCard(entry.thumbnailUrl);
    final channelName = widget.channelName;
    final channelAvatar = widget.channelAvatarUrl;
    final inLibrary = widget.inLibrary;
    final publishedLabel = discoverAgeLabel(
      l10n,
      Localizations.localeOf(context).toString(),
      entry.publishedAt,
    );
    final durationLabel = _durationLabel(entry);
    final metaStyle = tt.bodySmall?.copyWith(
      fontSize: 12.5,
      color: t.ink3,
      height: 1.3,
    );

    return Stack(
      children: [
        MediaCardTile(
          onTap: () => unawaited(_play()),
          thumbnailNetworkUrl: thumb,
          coverSeed: entry.videoId,
          isVideo: true,
          durationLabel: durationLabel,
          adding: _adding,
          inLibrary: inLibrary,
          metaHeight: discoverFeedTileMetaHeight,
          meta: Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DiscoverChannelAvatar(
                  url: channelAvatar,
                  displayName: channelName,
                  seed: entry.channelId,
                  size: 34,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        entry.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: tt.titleSmall?.copyWith(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          letterSpacing: enjoyLetterSpacing(context, -0.1),
                          height: 1.35,
                          color: t.ink,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              channelName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: metaStyle,
                            ),
                          ),
                          Text(
                            ' · $publishedLabel',
                            maxLines: 1,
                            style: metaStyle,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        if (!inLibrary && !_adding)
          PositionedDirectional(
            top: 0,
            end: 0,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => unawaited(_addToLibrary()),
              child: Padding(
                padding: EdgeInsets.all(t.space8),
                child: _DiscoverAddGlassPill(
                  label: l10n.discoverAddShort,
                  tooltip: l10n.discoverAddToLibraryAction,
                  onTap: () => unawaited(_addToLibrary()),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _DiscoverAddGlassPill extends StatelessWidget {
  const _DiscoverAddGlassPill({
    required this.label,
    required this.tooltip,
    required this.onTap,
  });

  final String label;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: EnjoyPressable(
        key: const ValueKey('discover-tile-add-pill'),
        onTap: onTap,
        shape: const StadiumBorder(),
        pressedScale: 0.94,
        semanticsLabel: tooltip,
        child: Container(
          constraints: const BoxConstraints(minHeight: 28),
          padding: const EdgeInsetsDirectional.fromSTEB(7, 4, 9, 4),
          decoration: mediaCardGlassPillDecoration(),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                EnjoyIcons.add,
                size: 12,
                color: MediaCardOverlayColors.foreground,
              ),
              const SizedBox(width: 4),
              Text(label, style: mediaCardGlassPillTextStyle(context)),
            ],
          ),
        ),
      ),
    );
  }
}
