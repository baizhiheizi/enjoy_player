/// Aurora press primitive — the tactile core behind custom tappables.
///
/// No ink ripple: a soft hover / press wash clipped to a continuous-corner
/// shape, a gentle press-scale, keyboard activation (Enter / Space), a focus
/// ring for keyboard users, the click cursor on desktop, and light haptics on
/// mobile. See ADR-0018 (shared primitives) and ADR-0089 (Aurora).
library;

import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/interaction/haptics.dart';
import 'package:enjoy_player/core/interaction/mouse_tracker_safe.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';

class EnjoyPressable extends StatefulWidget {
  const EnjoyPressable({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.borderRadius,
    this.shape,
    this.pressedScale = 0.975,
    this.hoverScale = 1.0,
    this.showHoverWash = true,
    this.washColor,
    this.showFocusRing = true,
    this.haptic = true,
    this.semanticsLabel,
    this.excludeSemantics = false,
    this.selected,
    this.focusNode,
    this.autofocus = false,
    this.mouseCursor,
    this.onHoverChanged,
  }) : assert(
         shape == null || borderRadius == null,
         'EnjoyPressable.shape owns the wash outline entirely — pass either '
         'shape or borderRadius, never both.',
       );

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// Shape of the hover wash and focus ring. Defaults to [EnjoyThemeTokens.radiusMd].
  final BorderRadius? borderRadius;

  /// Full outline override for the hover/press wash and focus ring — pass
  /// [CircleBorder] for circular chrome so the wash does not read as a
  /// superellipse halo inside the true circle. When null (the default) the
  /// wash uses a [RoundedSuperellipseBorder] built from [borderRadius];
  /// when set, [borderRadius] must be omitted. Mutually exclusive with
  /// [borderRadius].
  final OutlinedBorder? shape;

  /// Scale while the pointer is down (1.0 disables).
  final double pressedScale;

  /// Scale while hovered by a mouse (1.0 disables).
  final double hoverScale;

  /// Paint a subtle hover / press wash over [child].
  final bool showHoverWash;

  /// Base color of the wash (defaults to `onSurface`).
  final Color? washColor;

  final bool showFocusRing;
  final bool haptic;
  final String? semanticsLabel;
  final bool excludeSemantics;
  final bool? selected;
  final FocusNode? focusNode;
  final bool autofocus;
  final MouseCursor? mouseCursor;
  final ValueChanged<bool>? onHoverChanged;

  @override
  State<EnjoyPressable> createState() => _EnjoyPressableState();
}

class _EnjoyPressableState extends State<EnjoyPressable>
    with TickerProviderStateMixin {
  bool _hover = false;
  bool _pressed = false;
  bool _focused = false;

  AnimationController? _controller;
  double _currentScale = 1.0;
  double _currentWashAlpha = 0.0;
  double _scaleFrom = 1.0;
  double _scaleTo = 1.0;
  double _washFrom = 0.0;
  double _washTo = 0.0;
  Curve _activeCurve = Curves.easeOutCubic;

  bool get _enabled => widget.onTap != null || widget.onLongPress != null;

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  double _targetScale(bool instant) {
    if (instant || !_enabled) return 1.0;
    if (_pressed) return widget.pressedScale;
    if (_hover) return widget.hoverScale;
    return 1.0;
  }

  double _targetWashAlpha(bool light) {
    if (!widget.showHoverWash || !_enabled) return 0.0;
    if (_pressed) return light ? 0.07 : 0.09;
    if (_hover) return light ? 0.04 : 0.055;
    return 0.0;
  }

  double _sampledScale() {
    final ctrl = _controller;
    if (ctrl == null || !ctrl.isAnimating) return _currentScale;
    final t = _activeCurve.transform(ctrl.value);
    return lerpDouble(_scaleFrom, _scaleTo, t)!;
  }

  double _sampledWashAlpha() {
    final ctrl = _controller;
    if (ctrl == null || !ctrl.isAnimating) return _currentWashAlpha;
    final t = _activeCurve.transform(ctrl.value);
    return lerpDouble(_washFrom, _washTo, t)!;
  }

  void _onAnimationStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    _currentScale = _scaleTo;
    _currentWashAlpha = _washTo;
    if (!_hover && !_pressed && !_focused && mounted) {
      setState(() {});
    }
  }

  void _transitionVisuals() {
    if (!mounted) return;
    final instant = MediaQuery.disableAnimationsOf(context);
    final light = Theme.of(context).brightness == Brightness.light;
    final targetScale = _targetScale(instant);
    final targetWash = _targetWashAlpha(light);
    final fromScale = _sampledScale();
    final fromWash = _sampledWashAlpha();

    if (instant || (targetScale == fromScale && targetWash == fromWash)) {
      _controller?.stop();
      _currentScale = targetScale;
      _currentWashAlpha = targetWash;
      _scaleFrom = targetScale;
      _scaleTo = targetScale;
      _washFrom = targetWash;
      _washTo = targetWash;
      setState(() {});
      return;
    }

    final t = EnjoyThemeTokens.of(context);
    final ctrl = _controller ??= AnimationController(vsync: this)
      ..addStatusListener(_onAnimationStatus);
    _scaleFrom = fromScale;
    _scaleTo = targetScale;
    _washFrom = fromWash;
    _washTo = targetWash;
    if (_pressed) {
      ctrl.duration = const Duration(milliseconds: 90);
      _activeCurve = Curves.easeOut;
    } else {
      ctrl.duration = t.motionFast;
      _activeCurve = EnjoyThemeTokens.ease;
    }
    setState(() {});
    ctrl.forward(from: 0);
  }

  @override
  void didUpdateWidget(covariant EnjoyPressable oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.onTap != widget.onTap ||
        oldWidget.onLongPress != widget.onLongPress ||
        oldWidget.pressedScale != widget.pressedScale ||
        oldWidget.hoverScale != widget.hoverScale ||
        oldWidget.showHoverWash != widget.showHoverWash) {
      if (_hover ||
          _pressed ||
          _focused ||
          (_controller?.isAnimating ?? false)) {
        _transitionVisuals();
      }
    }
  }

  void _setHover(bool value) {
    runOutsideMouseTrackerIfMounted(() => mounted, () {
      if (_hover == value) return;
      _hover = value;
      _transitionVisuals();
      widget.onHoverChanged?.call(value);
    });
  }

  void _setPressed(bool value) {
    if (_pressed == value || !mounted) return;
    _pressed = value;
    _transitionVisuals();
  }

  void _activate() {
    final onTap = widget.onTap;
    if (onTap == null) return;
    if (widget.haptic) Haptics.selection(context);
    onTap();
  }

  BorderSide _ringSide(EnjoyThemeTokens t) {
    if (!_focused || !widget.showFocusRing) return BorderSide.none;
    return BorderSide(
      color: t.brandInk.withValues(alpha: 0.85),
      width: t.focusRingWidth,
    );
  }

  Widget _buildDecoratedCore(
    EnjoyThemeTokens t,
    Color wash,
    BorderRadius radius,
    double scale,
    double washAlpha,
  ) {
    final showRing = _focused && widget.showFocusRing;
    Widget result = widget.child;
    if (washAlpha > 0 || showRing) {
      final shape =
          widget.shape?.copyWith(side: _ringSide(t)) ??
          RoundedSuperellipseBorder(borderRadius: radius, side: _ringSide(t));
      result = DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: ShapeDecoration(
          color: wash.withValues(alpha: washAlpha),
          shape: shape,
        ),
        child: result,
      );
    }
    if (scale != 1.0) {
      result = Transform.scale(scale: scale, child: result);
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = _controller;
    final animating = ctrl != null && ctrl.isAnimating;
    final hasActiveVisual =
        animating ||
        _currentScale != 1.0 ||
        _currentWashAlpha > 0.0 ||
        (_focused && widget.showFocusRing);

    final Widget decoratedCore;
    if (!hasActiveVisual) {
      decoratedCore = widget.child;
    } else {
      final t = EnjoyThemeTokens.of(context);
      final cs = Theme.of(context).colorScheme;
      final radius = widget.borderRadius ?? BorderRadius.circular(t.radiusMd);
      final wash = widget.washColor ?? cs.onSurface;

      if (animating) {
        decoratedCore = AnimatedBuilder(
          animation: ctrl,
          builder: (context, _) => _buildDecoratedCore(
            t,
            wash,
            radius,
            _sampledScale(),
            _sampledWashAlpha(),
          ),
        );
      } else {
        decoratedCore = _buildDecoratedCore(
          t,
          wash,
          radius,
          _currentScale,
          _currentWashAlpha,
        );
      }
    }

    Widget core = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: _enabled ? (_) => _setPressed(true) : null,
      onTapUp: _enabled ? (_) => _setPressed(false) : null,
      onTapCancel: _enabled ? () => _setPressed(false) : null,
      onTap: widget.onTap == null ? null : _activate,
      onLongPress: widget.onLongPress == null
          ? null
          : () {
              _setPressed(false);
              if (widget.haptic) Haptics.impactMedium(context);
              widget.onLongPress!();
            },
      child: decoratedCore,
    );

    core = FocusableActionDetector(
      enabled: _enabled,
      focusNode: widget.focusNode,
      autofocus: widget.autofocus,
      mouseCursor:
          widget.mouseCursor ??
          (_enabled ? SystemMouseCursors.click : MouseCursor.defer),
      onShowHoverHighlight: _setHover,
      onShowFocusHighlight: (v) {
        if (_focused == v) return;
        setState(() => _focused = v);
      },
      actions: <Type, Action<Intent>>{
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            _activate();
            return null;
          },
        ),
      },
      child: core,
    );

    return Semantics(
      button: _enabled,
      enabled: _enabled,
      selected: widget.selected,
      label: widget.semanticsLabel,
      excludeSemantics: widget.excludeSemantics,
      child: core,
    );
  }
}
