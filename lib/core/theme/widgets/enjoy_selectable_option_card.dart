/// Selectable option chrome shared by checkout surfaces (ADR-0018).
library;

import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';

/// Superellipse plate for one selectable option.
///
/// While [selected] the plate fills with `primaryContainer` and outlines in
/// `primary` at 2 px; otherwise it stays transparent behind a 1 px
/// `outlineVariant` outline. The plate clips its child and presses through
/// [EnjoyPressable], which carries the selected semantics.
class EnjoySelectableOptionCard extends StatelessWidget {
  const EnjoySelectableOptionCard({
    required this.selected,
    required this.child,
    this.onTap,
    this.enabled = true,
    this.borderRadius,
    this.semanticsLabel,
    super.key,
  });

  final bool selected;
  final Widget child;

  /// Tap handler; a null handler renders the option inert.
  final VoidCallback? onTap;

  /// Gates [onTap] without dropping it.
  final bool enabled;

  /// Corner radius; defaults to [EnjoyThemeTokens.radiusMd].
  final BorderRadius? borderRadius;

  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final cs = Theme.of(context).colorScheme;
    final radius = borderRadius ?? BorderRadius.circular(t.radiusMd);

    return DecoratedBox(
      decoration: ShapeDecoration(
        color: selected ? cs.primaryContainer : Colors.transparent,
        shape: RoundedSuperellipseBorder(
          borderRadius: radius,
          side: BorderSide(
            color: selected ? cs.primary : cs.outlineVariant,
            width: selected ? 2 : 1,
          ),
        ),
      ),
      child: ClipRSuperellipse(
        borderRadius: radius,
        child: EnjoyPressable(
          borderRadius: radius,
          onTap: enabled ? onTap : null,
          selected: selected,
          semanticsLabel: semanticsLabel,
          child: child,
        ),
      ),
    );
  }
}
