/// Hover gradient scrim, frosted play glyph, and overflow trigger for media cards.
library;

import 'dart:async';
import 'dart:ui' show lerpDouble;

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/media_card/glass_overlays.dart';
import 'package:enjoy_player/core/theme/widgets/media_card/helpers.dart';
import 'package:enjoy_player/core/theme/widgets/media_card/overlay_colors.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

class MediaCardGradientScrim extends StatefulWidget {
  const MediaCardGradientScrim({
    super.key,
    required this.hover,
    required this.duration,
  });

  final bool hover;
  final Duration duration;

  @override
  State<MediaCardGradientScrim> createState() => _MediaCardGradientScrimState();
}

class _MediaCardGradientScrimState extends State<MediaCardGradientScrim>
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
  void didUpdateWidget(covariant MediaCardGradientScrim oldWidget) {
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

class MediaCardHoverPlayGlyph extends StatefulWidget {
  const MediaCardHoverPlayGlyph({
    super.key,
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
  State<MediaCardHoverPlayGlyph> createState() =>
      _MediaCardHoverPlayGlyphState();
}

class _MediaCardHoverPlayGlyphState extends State<MediaCardHoverPlayGlyph> {
  bool _engaged = false;
  Timer? _unmountTimer;

  @override
  void initState() {
    super.initState();
    _engaged = widget.hover;
  }

  @override
  void didUpdateWidget(covariant MediaCardHoverPlayGlyph oldWidget) {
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

/// Compact `⋯` trigger shown visibly on touch/compact widths and on hover on
/// desktop, keeping artwork corners uncluttered.
class MediaCardMoreTrigger extends StatelessWidget {
  const MediaCardMoreTrigger({
    super.key,
    required this.alwaysVisible,
    required this.hoverListenable,
    required this.onPressed,
    this.tooltip,
    this.size = 28,
  });

  final bool alwaysVisible;
  final ValueListenable<bool> hoverListenable;
  final VoidCallback onPressed;
  final String? tooltip;
  final double size;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final label = tooltip ?? MaterialLocalizations.of(context).showMenuTooltip;
    final button = Tooltip(
      message: label,
      child: EnjoyPressable(
        onTap: onPressed,
        shape: const CircleBorder(),
        pressedScale: 0.92,
        semanticsLabel: label,
        child: SizedBox(
          width: size,
          height: size,
          child: Center(child: Icon(EnjoyIcons.more, size: 17, color: t.ink3)),
        ),
      ),
    );
    if (alwaysVisible) return button;
    return ValueListenableBuilder<bool>(
      valueListenable: hoverListenable,
      child: button,
      builder: (context, hover, child) =>
          MediaCardHoverReveal(hover: hover, child: child!),
    );
  }
}
