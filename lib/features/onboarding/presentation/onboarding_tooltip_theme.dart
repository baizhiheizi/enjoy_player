/// Enjoy-aligned colors for showcase tooltips.
library;

import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:material_ui/material_ui.dart';

abstract final class OnboardingTooltipTheme {
  static TextStyle? titleStyle(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    return Theme.of(context).textTheme.titleSmall
        ?.copyWith(color: t.ink, fontWeight: FontWeight.w600);
  }

  static TextStyle? descriptionStyle(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    return Theme.of(context).textTheme.bodyMedium
        ?.copyWith(color: t.ink2, height: 1.35);
  }

  static Color tooltipBackground(BuildContext context) =>
      EnjoyThemeTokens.of(context).raised;

  static Color overlayColor(BuildContext context) =>
      EnjoyThemeTokens.of(context).scrim;

  static BorderRadius targetBorderRadius(BuildContext context) =>
      BorderRadius.circular(EnjoyThemeTokens.of(context).radiusControl);
}
