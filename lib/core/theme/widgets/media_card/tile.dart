/// Vertical [MediaCardTile] for grids (video / home) — Aurora.
///
/// The artwork *is* the card: continuous corners, a line edge, and a
/// hover that gently zooms the frame and reveals a glass play button. Meta
/// sits below on the page (no container), like a poster wall.
library;

import 'dart:io';

import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../enjoy_tokens.dart';
import 'artwork_stack.dart';
import 'glass_overlays.dart';
import 'helpers.dart';
import 'media_card_sync_badge.dart';
import 'mono_chips.dart';
import 'pressable.dart';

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
    this.meta,
    this.metaHeight = mediaCardTileMetaHeight,
  }) : assert(
         title == '' || meta == null,
         'MediaCardTile: pass either the built-in meta block '
         '(title/subtitle/language) or a custom meta widget, not both — '
         'meta replaces the built-in block.',
       );

  /// Title in the built-in meta block. Mutually exclusive with [meta]: the
  /// built-in block only renders when [meta] is null, and passing a non-empty
  /// [title] together with a [meta] widget trips the constructor assert.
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

  /// When non-null: on desktop, a corner delete control on the thumbnail; on
  /// Android / iOS, long-press opens a bottom sheet with delete (then the caller’s flow).
  final VoidCallback? onDelete;

  /// Label for hover tooltip and mobile delete sheet when [onDelete] is non-null.
  final String? deleteTooltip;

  /// When set, artwork participates in a [Hero] into the player transport tile.
  final String? heroArtworkMediaId;

  /// e.g. "YouTube" — top-left on artwork.
  final String? providerBadge;

  /// Cloud-sync state pill rendered on the thumbnail top-right.
  /// See [MediaCardSyncBadgePill].
  final MediaCardSyncBadge? cloudSyncBadge;

  /// When set, shown on the artwork's bottom-right corner.
  final String? durationLabel;

  /// Short language code (`EN`), drawn per [languagePlacement].
  final String? language;
  final MediaCardLanguagePlacement languagePlacement;
  final VoidCallback? onLanguageTap;
  final String? languageTooltip;

  /// Discover feed: while an "add to library" import is in flight, dim the
  /// artwork behind a spinner ([MediaCardAddingScrim]) and hide the hover
  /// play glyph. Off for home / library / cloud consumers.
  final bool adding;

  /// Discover feed: paint the in-library membership chip
  /// ([MediaCardInLibraryChip]) on the artwork's top-right corner — the same
  /// corner [cloudSyncBadge] would occupy, but the two are never combined.
  /// The tile never resolves membership itself (ADR-0088); callers pass the
  /// already-joined flag.
  final bool inLibrary;

  /// When non-null, replaces the built-in title/subtitle meta block under the
  /// artwork (Discover passes its channel-avatar row). The slot is at least
  /// [metaHeight] tall — the shared [mediaCardTileMetaHeight] box the built-in
  /// block renders in — so grid rows stay aligned whichever slot a caller
  /// uses. Content taller than the budget (two-line title, a fallback font
  /// with taller metrics, a larger platform text scale) grows the tile instead
  /// of overflowing, so callers must size their grid with
  /// [mediaCardTileGridAspectRatioForWidth] at the same [metaHeight] to keep
  /// the grown tile inside its cell. Mutually exclusive with [title]
  /// (constructor assert).
  final Widget? meta;

  /// Vertical budget for the meta slot, matched by the caller's grid aspect
  /// math. Defaults to the built-in block's [mediaCardTileMetaHeight]; a
  /// custom [meta] slot with a two-line title needs its own.
  final double metaHeight;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final radius = BorderRadius.circular(t.radiusTile);
    final pointerDelete =
        onDelete != null && showMediaCardPointerDeleteButton();
    final kindLabel = subtitle;

    return MediaCardPressable(
      onTap: onTap,
      onDelete: onDelete,
      deleteTooltip: deleteTooltip,
      showHoverWash: false,
      pressedScale: 0.98,
      borderRadius: radius,
      builder: (context, hoverListenable) {
        final artwork = ValueListenableBuilder<bool>(
          valueListenable: hoverListenable,
          builder: (context, hover, _) {
            return MediaCardArtworkStack(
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
              hover: hover,
              underHairlineOverlays: [
                IgnorePointer(
                  child: AnimatedOpacity(
                    opacity: hover ? 1 : 0.7,
                    duration: t.motionFast,
                    child: const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: [0, 0.28, 0.62, 1],
                          colors: [
                            Color(0x1E000000),
                            Color(0x00000000),
                            Color(0x00000000),
                            Color(0x38000000),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                IgnorePointer(
                  child: Center(
                    child: AnimatedOpacity(
                      opacity: hover && !adding ? 1 : 0,
                      duration: t.motionFast,
                      child: AnimatedScale(
                        scale: hover && !adding ? 1 : 0.85,
                        duration: t.motionStandard,
                        curve: EnjoyThemeTokens.ease,
                        child: const MediaCardPlayGlyph(),
                      ),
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
                    child: MediaCardHoverReveal(
                      hover: hover,
                      child: MediaCardGlassIconButton(
                        icon: EnjoyIcons.delete,
                        tooltip: mediaCardDeleteTooltip(context, deleteTooltip),
                        onPressed: onDelete!,
                      ),
                    ),
                  ),
              ],
            );
          },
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
                  Padding(
                    padding: const EdgeInsets.fromLTRB(0, 10, 0, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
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
                                  letterSpacing: -0.1,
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
                          Text(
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
                        ],
                      ],
                    ),
                  ),
            ),
          ],
        );
      },
    );
  }
}
