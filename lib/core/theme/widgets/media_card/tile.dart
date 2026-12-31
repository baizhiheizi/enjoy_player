/// Vertical [MediaCardTile] for grids (video / home) — Aurora.
///
/// The artwork *is* the card: continuous corners, a line edge, and a
/// hover that gently zooms the frame and reveals a glass play button. Meta
/// sits below on the page (no container), like a poster wall.
library;

import 'dart:io';

import 'package:enjoy_player/core/platform/mobile_platform.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/media_card/artwork_stack.dart';
import 'package:enjoy_player/core/theme/widgets/media_card/glass_overlays.dart';
import 'package:enjoy_player/core/theme/widgets/media_card/helpers.dart';
import 'package:enjoy_player/core/theme/widgets/media_card/media_card_sync_badge.dart';
import 'package:enjoy_player/core/theme/widgets/media_card/mono_chips.dart';
import 'package:enjoy_player/core/theme/widgets/media_card/pressable.dart';
import 'package:enjoy_player/core/theme/widgets/media_card/tile_overlays.dart';
import 'package:material_ui/material_ui.dart';

class MediaCardTile extends StatelessWidget {
  const MediaCardTile({
    super.key,
    this.title = '',
    required this.onTap,
    this.thumbnailFile,
    this.thumbnailNetworkUrl,
    this.coverSeed,
    this.subtitle,
    this.isVideo = false,
    this.accentColor,
    this.onDelete,
    this.deleteTooltip,
    this.onMoreActions,
    this.moreActionsTooltip,
    this.providerBadge,
    this.cloudSyncBadge,
    this.durationLabel,
    this.language,
    this.languagePlacement = MediaCardLanguagePlacement.cover,
    this.onLanguageTap,
    this.languageTooltip,
    this.heroArtworkMediaId,
    this.adding = false,
    this.inLibrary = false,
    this.topEndOverlay,
    this.meta,
    this.metaHeight = mediaCardTileMetaHeight,
  }) : assert(
         title == '' || meta == null,
         'MediaCardTile: pass either the built-in meta block '
         '(title/subtitle/language) or a custom meta widget, not both — '
         'meta replaces the built-in block.',
       );

  /// Title in the built-in meta block. Mutually exclusive with [meta].
  final String title;
  final VoidCallback onTap;
  final File? thumbnailFile;

  /// When [thumbnailFile] is null, optional `http(s)` artwork (e.g. cloud index).
  final String? thumbnailNetworkUrl;

  /// When [thumbnailFile] is null or fails to load, used for generative cover art.
  final String? coverSeed;
  final String? subtitle;
  final bool isVideo;
  final Color? accentColor;

  /// Desktop hover corner delete control; mobile long-press fallback when
  /// [onMoreActions] is null.
  final VoidCallback? onDelete;

  /// Label for hover tooltip and mobile delete sheet when [onDelete] is set.
  final String? deleteTooltip;

  /// Overflow actions (`⋯`) rendered in the meta row (always visible on phone
  /// / compact widths, hover-revealed on desktop) and on mobile long-press.
  final VoidCallback? onMoreActions;
  final String? moreActionsTooltip;

  /// When set, artwork participates in a [Hero] into the player transport tile.
  final String? heroArtworkMediaId;

  /// e.g. "YouTube" — top-left on artwork.
  final String? providerBadge;

  /// Cloud-sync state pill rendered on the thumbnail top-right.
  final MediaCardSyncBadge? cloudSyncBadge;

  /// When set, shown on the artwork's bottom-right corner.
  final String? durationLabel;

  /// Short language code (`EN`), drawn per [languagePlacement].
  final String? language;
  final MediaCardLanguagePlacement languagePlacement;
  final VoidCallback? onLanguageTap;
  final String? languageTooltip;

  /// Dims the artwork behind [MediaCardAddingScrim] while adding to library.
  final bool adding;

  /// Paints [MediaCardInLibraryChip] on the artwork's top-right corner.
  final bool inLibrary;

  /// Optional action control at the artwork's top-right corner (e.g. cloud
  /// add-to-library glass button) when neither [inLibrary] nor [adding] apply.
  final Widget? topEndOverlay;

  /// Optional replacement for the built-in title/subtitle meta block.
  final Widget? meta;

  /// Vertical budget for the meta slot, matched by the caller's grid math.
  final double metaHeight;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final radius = BorderRadius.circular(t.radiusTile);
    final compactViewport =
        isMobilePlatform ||
        MediaQuery.sizeOf(context).width < t.breakpointCompact;
    final pointerDelete =
        onDelete != null &&
        showMediaCardPointerDeleteButton() &&
        !compactViewport;
    final kindLabel = subtitle;

    return MediaCardPressable(
      onTap: onTap,
      onMoreActions: onMoreActions,
      onDelete: onDelete,
      deleteTooltip: deleteTooltip,
      showHoverWash: false,
      pressedScale: 0.98,
      borderRadius: radius,
      builder: (context, hoverListenable) {
        final artwork = MediaCardArtworkStack(
          borderRadius: radius,
          thumbnailFile: thumbnailFile,
          thumbnailNetworkUrl: thumbnailNetworkUrl,
          coverSeed: coverSeed,
          isVideo: isVideo,
          heroArtworkMediaId: heroArtworkMediaId,
          providerBadge: providerBadge,
          cloudSyncBadge: cloudSyncBadge,
          syncBadgeRightInset: pointerDelete ? 44 : null,
          zoomOnHover: true,
          hoverListenable: hoverListenable,
          underHairlineOverlays: [
            IgnorePointer(
              child: ValueListenableBuilder<bool>(
                valueListenable: hoverListenable,
                builder: (context, hover, _) => MediaCardGradientScrim(
                  hover: hover,
                  duration: t.motionFast,
                ),
              ),
            ),
            IgnorePointer(
              child: ValueListenableBuilder<bool>(
                valueListenable: hoverListenable,
                builder: (context, hover, _) => MediaCardHoverPlayGlyph(
                  hover: hover,
                  adding: adding,
                  fadeDuration: t.motionFast,
                  scaleDuration: t.motionStandard,
                ),
              ),
            ),
            if (adding) const MediaCardAddingScrim(),
          ],
          underBadgeOverlays: [
            if (inLibrary)
              PositionedDirectional(
                top: t.space8,
                end: t.space8,
                child: const MediaCardInLibraryChip(),
              ),
          ],
          overlays: [
            if (topEndOverlay != null && !inLibrary && !adding)
              PositionedDirectional(
                top: t.space8,
                end: t.space8,
                child: topEndOverlay!,
              ),
            if (language != null &&
                languagePlacement == MediaCardLanguagePlacement.cover)
              PositionedDirectional(
                start: t.space8,
                bottom: t.space8,
                child: MediaCardCoverLanguageChip(
                  label: language!,
                  onTap: onLanguageTap,
                  tooltip: languageTooltip,
                ),
              ),
            if (durationLabel != null && durationLabel!.isNotEmpty)
              PositionedDirectional(
                end: t.space8,
                bottom: t.space8,
                child: MediaCardDurationBadge(label: durationLabel!),
              ),
            if (pointerDelete)
              PositionedDirectional(
                top: 6,
                end: 6,
                child: ValueListenableBuilder<bool>(
                  valueListenable: hoverListenable,
                  child: MediaCardGlassIconButton(
                    icon: EnjoyIcons.delete,
                    tooltip: mediaCardDeleteTooltip(context, deleteTooltip),
                    onPressed: onDelete!,
                  ),
                  builder: (context, hover, child) =>
                      MediaCardHoverReveal(hover: hover, child: child!),
                ),
              ),
          ],
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            AspectRatio(aspectRatio: 16 / 9, child: artwork),
            ConstrainedBox(
              constraints: BoxConstraints(minHeight: metaHeight),
              child:
                  meta ??
                  Stack(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(0, 10, 0, 0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Text(
                                    title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: tt.titleSmall?.copyWith(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: enjoyLetterSpacing(
                                        context,
                                        -0.1,
                                      ),
                                      height: 1.35,
                                      color: t.ink,
                                    ),
                                  ),
                                ),
                                if (language != null &&
                                    languagePlacement ==
                                        MediaCardLanguagePlacement.title) ...[
                                  const SizedBox(width: 8),
                                  MediaCardTitleLanguage(
                                    label: language!,
                                    onTap: onLanguageTap,
                                    tooltip: languageTooltip,
                                  ),
                                ],
                              ],
                            ),
                            if (kindLabel != null) ...[
                              const SizedBox(height: 4),
                              Padding(
                                padding: EdgeInsetsDirectional.only(
                                  end: onMoreActions != null
                                      ? (compactViewport ? 40 : 30)
                                      : 0,
                                ),
                                child: Text(
                                  kindLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: tt.bodySmall?.copyWith(
                                    fontSize: 12.5,
                                    color: t.ink3,
                                    height: 1.3,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (onMoreActions != null)
                        PositionedDirectional(
                          bottom: 0,
                          end: 0,
                          child: MediaCardMoreTrigger(
                            alwaysVisible: compactViewport,
                            hoverListenable: hoverListenable,
                            tooltip: moreActionsTooltip,
                            onPressed: onMoreActions!,
                            size: compactViewport ? t.iconButtonSizePhone : 28,
                          ),
                        ),
                    ],
                  ),
            ),
          ],
        );
      },
    );
  }
}
