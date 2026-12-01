part of 'enjoy_button.dart';

class _BrandFill extends StatelessWidget {
  const _BrandFill({
    required this.t,
    required this.states,
    required this.radius,
    required this.child,
  });

  final EnjoyThemeTokens t;
  final Set<WidgetState> states;
  final double radius;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final light = Theme.of(context).brightness == Brightness.light;
    final disabled = states.contains(WidgetState.disabled);
    final pressed = states.contains(WidgetState.pressed);
    final hovered = states.contains(WidgetState.hovered);
    final wash = pressed
        ? Colors.black.withValues(alpha: 0.10)
        : hovered
        ? Colors.white.withValues(alpha: 0.08)
        : null;
    final shape = RoundedSuperellipseBorder(
      borderRadius: BorderRadius.circular(radius),
      side: disabled
          ? BorderSide.none
          : BorderSide(
              color: Colors.white.withValues(alpha: light ? 0.22 : 0.16),
            ),
    );
    return DecoratedBox(
      decoration: ShapeDecoration(
        gradient: t.brand,
        shape: shape,
        shadows: disabled
            ? const []
            : pressed
            ? t.shadowLift
            : t.shadowBrandButton,
      ),
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: ShapeDecoration(
          color: wash,
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(radius),
          ),
        ),
        child: child,
      ),
    );
  }
}
