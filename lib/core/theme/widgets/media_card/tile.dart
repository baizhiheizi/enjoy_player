/// Vertical [MediaCardTile] for grids (video / home) — Aurora.
///
/// The artwork *is* the card: continuous corners, a line edge, and a
/// hover that gently zooms the frame and reveals a glass play button. Meta
/// sits below on the page (no container), like a poster wall.
library;

import 'dart:async';
import 'dart:io';
import 'dart:ui' show lerpDouble;

import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/media_card/artwork_stack.dart';
import 'package:enjoy_player/core/theme/widgets/media_card/glass_overlays.dart';
import 'package:enjoy_player/core/theme/widgets/media_card/helpers.dart';
import 'package:enjoy_player/core/theme/widgets/media_card/media_card_sync_badge.dart';
import 'package:enjoy_player/core/theme/widgets/media_card/mono_chips.dart';
import 'package:enjoy_player/core/theme/widgets/media_card/overlay_colors.dart';
import 'package:enjoy_player/core/theme/widgets/media_card/pressable.dart';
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
                builder: (context, hover, _) => _MediaCardGradientScrim(
                  hover: hover,
                  duration: t.motionFast,
                ),
              ),
            ),
            IgnorePointer(
              child: ValueListenableBuilder<bool>(
                valueListenable: hoverListenable,
                builder: (context, hover, _) => _MediaCardHoverPlayGlyph(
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

class _MediaCardGradientScrim extends StatefulWidget {
  const _MediaCardGradientScrim({required this.hover, required this.duration});

  final bool hover;
  final Duration duration;

  @override
  State<_MediaCardGradientScrim> createState() =>
      _MediaCardGradientScrimState();
}

class _MediaCardGradientScrimState extends State<_MediaCardGradientScrim>
    with SingleTickerProviderStateMixin {
  static const _stops = <double>[0, 0.28, 0.62, 1];
  static const _restingDecoration = BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      stops: _stops,
      colors: <Color>[
        MediaCardOverlayColors.scrimTopResting,
        MediaCardOverlayColors.transparent,
        MediaCardOverlayColors.transparent,
        MediaCardOverlayColors.scrimBottomResting,
      ],
    ),
  );
  static const _hoverDecoration = BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      stops: _stops,
      colors: <Color>[
        MediaCardOverlayColors.scrimTopHover,
        MediaCardOverlayColors.transparent,
        MediaCardOverlayColors.transparent,
        MediaCardOverlayColors.scrimBottomHover,
      ],
    ),
  );

  AnimationController? _controller;
  double _factor = 0.0;
  double _from = 0.0;
  double _to = 0.0;

  @override
  void initState() {
    super.initState();
    _factor = widget.hover ? 1.0 : 0.0;
    _from = _factor;
    _to = _factor;
  }

  @override
  void didUpdateWidget(covariant _MediaCardGradientScrim oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.hover == widget.hover) return;
    final target = widget.hover ? 1.0 : 0.0;
    final instant = MediaQuery.disableAnimationsOf(context);
    if (instant || widget.duration == Duration.zero) {
      _controller?.stop();
      _factor = target;
      _from = target;
      _to = target;
      return;
    }
    final ctrl = _controller ??=
        AnimationController(vsync: this, duration: widget.duration)
          ..addStatusListener((status) {
            if (status == AnimationStatus.completed) {
              _factor = _to;
              if (!widget.hover && mounted) setState(() {});
            }
          });
    ctrl.duration = widget.duration;
    _from = ctrl.isAnimating ? lerpDouble(_from, _to, ctrl.value)! : _factor;
    _to = target;
    ctrl.forward(from: 0);
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = _controller;
    if (ctrl == null || !ctrl.isAnimating) {
      return DecoratedBox(
        decoration: widget.hover ? _hoverDecoration : _restingDecoration,
      );
    }
    return AnimatedBuilder(
      animation: ctrl,
      builder: (context, _) {
        final t = lerpDouble(_from, _to, ctrl.value)!;
        return DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: _stops,
              colors: <Color>[
                Color.lerp(
                  MediaCardOverlayColors.scrimTopResting,
                  MediaCardOverlayColors.scrimTopHover,
                  t,
                )!,
                MediaCardOverlayColors.transparent,
                MediaCardOverlayColors.transparent,
                Color.lerp(
                  MediaCardOverlayColors.scrimBottomResting,
                  MediaCardOverlayColors.scrimBottomHover,
                  t,
                )!,
              ],
            ),
          ),
        );
      },
    );
  }
}

class _MediaCardHoverPlayGlyph extends StatefulWidget {
  const _MediaCardHoverPlayGlyph({
    required this.hover,
    required this.adding,
    required this.fadeDuration,
    required this.scaleDuration,
  });

  final bool hover;
  final bool adding;
  final Duration fadeDuration;
  final Duration scaleDuration;

  @override
  State<_MediaCardHoverPlayGlyph> createState() =>
      _MediaCardHoverPlayGlyphState();
}

class _MediaCardHoverPlayGlyphState extends State<_MediaCardHoverPlayGlyph> {
  bool _engaged = false;
  Timer? _unmountTimer;

  @override
  void initState() {
    super.initState();
    _engaged = widget.hover;
  }

  @override
  void didUpdateWidget(covariant _MediaCardHoverPlayGlyph oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.hover) {
      _unmountTimer?.cancel();
      _unmountTimer = null;
      _engaged = true;
    } else if (_engaged && _unmountTimer == null) {
      final delay = widget.fadeDuration > widget.scaleDuration
          ? widget.fadeDuration
          : widget.scaleDuration;
      _unmountTimer = Timer(delay, () {
        _unmountTimer = null;
        if (!widget.hover && mounted) {
          setState(() => _engaged = false);
        }
      });
    }
  }

  @override
  void dispose() {
    _unmountTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_engaged) return const SizedBox.shrink();
    final visible = widget.hover && !widget.adding;
    return Center(
      child: AnimatedOpacity(
        opacity: visible ? 1 : 0,
        duration: widget.fadeDuration,
        child: AnimatedScale(
          scale: visible ? 1 : 0.85,
          duration: widget.scaleDuration,
          curve: EnjoyThemeTokens.ease,
          child: const MediaCardPlayGlyph(),
        ),
      ),
    );
  }
}
