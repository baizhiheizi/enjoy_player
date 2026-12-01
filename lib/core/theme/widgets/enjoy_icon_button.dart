part of 'enjoy_button.dart';

/// Square icon-only action (continuous corners) in the same variants as
/// [EnjoyButton] — for compact headers and toolbars.
class EnjoyIconButton extends StatefulWidget {
  const EnjoyIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    required this.tooltip,
    this.variant = EnjoyButtonVariant.secondary,
    this.size,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String tooltip;
  final EnjoyButtonVariant variant;

  /// Fixed edge; defaults to 40 on desktop and 44 on phone.
  final double? size;

  @override
  State<EnjoyIconButton> createState() => _EnjoyIconButtonState();
}

class _EnjoyIconButtonState extends State<EnjoyIconButton> {
  final _states = WidgetStatesController();
  bool _pressed = false;

  @override
  void initState() {
    super.initState();
    _states.addListener(_onStates);
  }

  @override
  void dispose() {
    _states
      ..removeListener(_onStates)
      ..dispose();
    super.dispose();
  }

  void _onStates() {
    final pressed = _states.value.contains(WidgetState.pressed);
    if (pressed != _pressed && mounted) setState(() => _pressed = pressed);
  }

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final cs = Theme.of(context).colorScheme;
    final light = Theme.of(context).brightness == Brightness.light;
    final resolvedSize =
        widget.size ??
        (MediaQuery.sizeOf(context).width < t.breakpointCompact
            ? t.iconButtonSizePhone
            : t.iconButtonSize);
    final radius = resolvedSize * 0.32;
    final shape = RoundedSuperellipseBorder(
      borderRadius: BorderRadius.circular(radius),
    );
    final hoverBorder =
        Color.lerp(t.line, t.ink, light ? 0.14 : 0.18) ?? t.line;
    final (
      Color bg,
      Color fg,
      BorderSide side,
      ButtonLayerBuilder? builder,
    ) = switch (widget.variant) {
      EnjoyButtonVariant.brand => (
        Colors.transparent,
        Colors.white,
        BorderSide.none,
        (context, states, child) =>
            _BrandFill(t: t, states: states, radius: radius, child: child),
      ),
      EnjoyButtonVariant.primary => (
        t.primary,
        t.onPrimary,
        BorderSide.none,
        null,
      ),
      EnjoyButtonVariant.secondary => (
        t.paper,
        cs.onSurface,
        BorderSide(color: t.line),
        null,
      ),
      EnjoyButtonVariant.tonal => (
        t.paper,
        cs.onSurface,
        BorderSide(color: t.line),
        null,
      ),
      EnjoyButtonVariant.ghost => (
        Colors.transparent,
        t.ink2,
        BorderSide.none,
        null,
      ),
      EnjoyButtonVariant.destructive => (
        t.danger,
        Colors.white,
        BorderSide.none,
        null,
      ),
    };

    Widget button = IconButton(
      tooltip: widget.tooltip,
      statesController: _states,
      onPressed: widget.onPressed == null
          ? null
          : () {
              Haptics.selection(context);
              widget.onPressed!();
            },
      icon: Icon(widget.icon, size: resolvedSize * 0.48),
      style: ButtonStyle(
        fixedSize: WidgetStatePropertyAll(Size(resolvedSize, resolvedSize)),
        minimumSize: WidgetStatePropertyAll(Size(resolvedSize, resolvedSize)),
        padding: const WidgetStatePropertyAll(EdgeInsets.zero),
        backgroundColor: WidgetStatePropertyAll(bg),
        foregroundColor: WidgetStatePropertyAll(fg),
        side: WidgetStateProperty.resolveWith((s) {
          if (side == BorderSide.none) return BorderSide.none;
          if (s.contains(WidgetState.hovered)) {
            return BorderSide(color: hoverBorder);
          }
          return side;
        }),
        shape: WidgetStatePropertyAll(shape),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        splashFactory: NoSplash.splashFactory,
        backgroundBuilder: builder,
      ),
    );

    if (light &&
        widget.onPressed != null &&
        (widget.variant == EnjoyButtonVariant.secondary ||
            widget.variant == EnjoyButtonVariant.tonal)) {
      button = DecoratedBox(
        decoration: ShapeDecoration(shape: shape, shadows: t.shadowLift),
        child: button,
      );
    }

    final instant = MediaQuery.disableAnimationsOf(context);
    return AnimatedScale(
      scale: _pressed && !instant ? 0.94 : 1,
      duration: _pressed ? const Duration(milliseconds: 90) : t.motionFast,
      curve: _pressed ? Curves.easeOut : EnjoyThemeTokens.ease,
      child: button,
    );
  }
}
