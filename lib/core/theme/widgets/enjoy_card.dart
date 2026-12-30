/// Duet card surface — paper with a line outline and the lift shadow
/// instead of Material elevation.
library;

import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/theme/enjoy_tokens.dart';

class EnjoyCard extends StatelessWidget {
  const EnjoyCard({
    super.key,
    required this.child,
    this.padding,
    this.radius,
    this.color,
    this.elevated = true,
    this.clip = false,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;

  /// Corner radius; defaults to [EnjoyThemeTokens.radiusCard].
  final double? radius;

  /// Fill; defaults to [EnjoyThemeTokens.paper].
  final Color? color;

  /// Resting ambient shadow (light) — set false for nested / flat cards.
  final bool elevated;

  final bool clip;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final body = Padding(padding: padding ?? EdgeInsets.zero, child: child);
    return DecoratedBox(
      decoration: enjoyCardDecoration(
        context,
        radius: radius,
        color: color,
        elevated: elevated,
      ),
      child: clip
          ? ClipRSuperellipse(
              borderRadius: BorderRadius.circular(radius ?? t.radiusCard),
              clipBehavior: Clip.antiAlias,
              child: body,
            )
          : body,
    );
  }
}

/// Shared card decoration so bespoke surfaces (hero cards, insight tiles)
/// match [EnjoyCard] exactly.
ShapeDecoration enjoyCardDecoration(
  BuildContext context, {
  double? radius,
  Color? color,
  bool elevated = true,
  Gradient? gradient,
}) {
  final t = EnjoyThemeTokens.of(context);
  return ShapeDecoration(
    color: gradient == null ? (color ?? t.paper) : null,
    gradient: gradient,
    shape: RoundedSuperellipseBorder(
      borderRadius: BorderRadius.circular(radius ?? t.radiusCard),
      side: BorderSide(color: t.line),
    ),
    shadows: elevated ? t.shadowLift : const [],
  );
}
