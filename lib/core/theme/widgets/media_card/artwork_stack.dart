/// Shared clipped artwork frame and badge-overlay stack for media cards.
library;

import 'dart:io';
import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'glass_overlays.dart';
import 'helpers.dart';
import 'media_card_sync_badge.dart';
import 'thumbnail.dart';

/// Artwork container shared by [MediaCardTile] and [MediaCardRow]:
/// superellipse shadow + clip, optional hover zoom, hero thumbnail shell,
/// hairline overlay, and provider / cloud-sync corner badges.
class MediaCardArtworkStack extends StatelessWidget {
  const MediaCardArtworkStack({
    super.key,
    required this.borderRadius,
    required this.thumbnailFile,
    this.thumbnailNetworkUrl,
    required this.coverSeed,
    required this.isVideo,
    this.thumbnailWidth,
    this.heroArtworkMediaId,
    this.providerBadge,
    this.cloudSyncBadge,
    this.compact = false,
    this.syncBadgeRightInset,
    this.zoomOnHover = false,
    this.hover = false,
    this.underHairlineOverlays = const [],
    this.underBadgeOverlays = const [],
    this.overlays = const [],
  });

  final BorderRadius borderRadius;
  final File? thumbnailFile;
  final String? thumbnailNetworkUrl;
  final String? coverSeed;
  final bool isVideo;
  final double? thumbnailWidth;
  final String? heroArtworkMediaId;
  final String? providerBadge;
  final MediaCardSyncBadge? cloudSyncBadge;

  /// Uses 3 px corner insets and a compact provider pill (for list rows).
  final bool compact;

  /// Overrides the top-right sync pill's horizontal inset (e.g. to clear a
  /// pointer delete button on tiles).
  final double? syncBadgeRightInset;

  /// Enables the tile hover zoom and floating shadow elevation.
  final bool zoomOnHover;
  final bool hover;

  /// Layers painted above the thumbnail and below the hairline border.
  final List<Widget> underHairlineOverlays;

  /// Layers painted above the hairline border and below the corner badges.
  final List<Widget> underBadgeOverlays;

  /// Additional corner overlays painted above the hairline and default badges.
  final List<Widget> overlays;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final cs = Theme.of(context).colorScheme;
    final light = Theme.of(context).brightness == Brightness.light;
    final instant = MediaQuery.disableAnimationsOf(context);
    final badgeInset = compact ? 3.0 : t.space8;

    Widget artwork = mediaCardHeroArtworkShell(
      heroArtworkMediaId,
      MediaCardThumbnail(
        file: thumbnailFile,
        networkUrl: thumbnailNetworkUrl,
        coverSeed: coverSeed,
        isVideo: isVideo,
        cs: cs,
        width: thumbnailWidth,
      ),
    );
    if (zoomOnHover && !instant) {
      artwork = _HoverZoomArtwork(
        hover: hover,
        duration: t.motionStandard,
        child: artwork,
      );
    }

    return DecoratedBox(
      decoration: ShapeDecoration(
        shape: RoundedSuperellipseBorder(borderRadius: borderRadius),
        shadows: zoomOnHover && hover
            ? t.shadowFloat
            : (light ? t.shadowLift : const <BoxShadow>[]),
      ),
      child: ClipRSuperellipse(
        borderRadius: borderRadius,
        child: Stack(
          fit: StackFit.expand,
          children: [
            artwork,
            ...underHairlineOverlays,
            mediaCardArtworkHairlineOverlay(
              borderRadius: borderRadius,
              light: light,
            ),
            ...underBadgeOverlays,
            if (providerBadge != null && providerBadge!.isNotEmpty)
              PositionedDirectional(
                top: badgeInset,
                start: badgeInset,
                child: MediaCardProviderBadgePill(
                  label: providerBadge!,
                  compact: compact,
                ),
              ),
            if (cloudSyncBadge != null)
              PositionedDirectional(
                top: badgeInset,
                end: syncBadgeRightInset ?? badgeInset,
                child: MediaCardSyncBadgePill(state: cloudSyncBadge!),
              ),
            ...overlays,
          ],
        ),
      ),
    );
  }
}

class _HoverZoomArtwork extends StatefulWidget {
  const _HoverZoomArtwork({
    required this.hover,
    required this.duration,
    required this.child,
  });

  final bool hover;
  final Duration duration;
  final Widget child;

  @override
  State<_HoverZoomArtwork> createState() => _HoverZoomArtworkState();
}

class _HoverZoomArtworkState extends State<_HoverZoomArtwork>
    with SingleTickerProviderStateMixin {
  static const _hoverScale = 1.035;

  AnimationController? _controller;
  double _currentScale = 1.0;
  double _fromScale = 1.0;
  double _toScale = 1.0;

  @override
  void initState() {
    super.initState();
    _currentScale = widget.hover ? _hoverScale : 1.0;
    _fromScale = _currentScale;
    _toScale = _currentScale;
  }

  @override
  void didUpdateWidget(covariant _HoverZoomArtwork oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.hover == widget.hover) return;
    final target = widget.hover ? _hoverScale : 1.0;
    final ctrl = _controller ??=
        AnimationController(vsync: this, duration: widget.duration)
          ..addStatusListener((status) {
            if (status == AnimationStatus.completed) {
              _currentScale = _toScale;
              if (!widget.hover && mounted) setState(() {});
            }
          });
    ctrl.duration = widget.duration;
    _fromScale = ctrl.isAnimating
        ? lerpDouble(
            _fromScale,
            _toScale,
            EnjoyThemeTokens.ease.transform(ctrl.value),
          )!
        : _currentScale;
    _toScale = target;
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
    final animating = ctrl != null && ctrl.isAnimating;
    if (!animating && _currentScale == 1.0 && !widget.hover) {
      return widget.child;
    }
    if (animating) {
      return AnimatedBuilder(
        animation: ctrl,
        child: widget.child,
        builder: (context, child) {
          final t = EnjoyThemeTokens.ease.transform(ctrl.value);
          return Transform.scale(
            scale: lerpDouble(_fromScale, _toScale, t)!,
            child: child,
          );
        },
      );
    }
    return Transform.scale(
      scale: widget.hover ? _hoverScale : _currentScale,
      child: widget.child,
    );
  }
}
