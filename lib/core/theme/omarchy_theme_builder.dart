/// Maps an [OmarchyPalette] onto Material [ColorScheme] and [EnjoyThemeTokens].
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'colors.dart';
import 'enjoy_tokens.dart';
import 'omarchy_palette.dart';

const Color _kContrastDarkInk = Color(0xFF111317);
const Color _kContrastLightInk = Color(0xFFFFFFFF);

/// Picks dark or white ink to maximize WCAG contrast against [background].
Color contrastInkOn(Color background) {
  final bgLum = background.computeLuminance();
  final darkRatio =
      (bgLum + 0.05) / (_kContrastDarkInk.computeLuminance() + 0.05);
  final lightRatio =
      (_kContrastLightInk.computeLuminance() + 0.05) / (bgLum + 0.05);
  return darkRatio >= lightRatio ? _kContrastDarkInk : _kContrastLightInk;
}

double _contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final lighter = math.max(la, lb);
  final darker = math.min(la, lb);
  return (lighter + 0.05) / (darker + 0.05);
}

Color _ensureLegibleInk(
  Color candidate,
  Color background,
  Color fallbackTarget,
  double minRatio,
) {
  if (_contrastRatio(candidate, background) >= minRatio) {
    return candidate;
  }
  for (var step = 1; step <= 10; step++) {
    final mixed = Color.lerp(candidate, fallbackTarget, step / 10)!;
    if (_contrastRatio(mixed, background) >= minRatio) {
      return mixed;
    }
  }
  return fallbackTarget;
}

/// Builds the [ColorScheme] and [EnjoyThemeTokens] derived from [palette].
({ColorScheme colorScheme, EnjoyThemeTokens tokens})
buildOmarchySchemeAndTokens(OmarchyPalette palette) {
  final light = palette.brightness == Brightness.light;
  final ground = palette.background;
  final ink = _ensureLegibleInk(
    palette.foreground,
    ground,
    light ? AppColors.inkLight : AppColors.inkDark,
    7.0,
  );
  final ink2 = _ensureLegibleInk(palette.lightForeground, ground, ink, 4.5);
  final ink3 = _ensureLegibleInk(palette.muted, ground, ink2, 3.1);

  final paper = light
      ? Color.lerp(palette.lighterBackground, Colors.white, 0.5)!
      : palette.lighterBackground;
  final raised = light
      ? Colors.white
      : Color.lerp(palette.lighterBackground, ink, 0.07)!;
  final sunk = light ? palette.darkBackground : palette.darkBackground;
  final line = Color.lerp(ground, ink, light ? 0.14 : 0.16)!;
  final shape = Color.lerp(ground, ink, light ? 0.18 : 0.22)!;

  final brandInk = _ensureLegibleInk(palette.accent, ground, ink, 4.2);
  final primary = palette.accent;
  final onPrimary = contrastInkOn(primary);
  final brandSoft = Color.lerp(
    palette.selection,
    primary,
    0.25,
  )!.withValues(alpha: light ? 0.18 : 0.26);

  final original = palette.blue;
  final originalInk = _ensureLegibleInk(palette.blue, ground, ink, 4.2);
  final originalSoft = original.withValues(alpha: light ? 0.14 : 0.18);
  final originalLine = original.withValues(alpha: light ? 0.35 : 0.45);

  final you = palette.magenta;
  final youInk = _ensureLegibleInk(palette.magenta, ground, ink, 4.2);
  final youSoft = you.withValues(alpha: light ? 0.14 : 0.18);
  final youLine = you.withValues(alpha: light ? 0.35 : 0.48);
  final onYou = contrastInkOn(you);

  final danger = _ensureLegibleInk(palette.red, ground, ink, 4.2);
  final scoreGood = _ensureLegibleInk(palette.green, ground, ink, 4.2);
  final scoreWarn = _ensureLegibleInk(palette.orange, ground, ink, 4.2);
  final onDanger = contrastInkOn(danger);

  final cs = ColorScheme(
    brightness: palette.brightness,
    primary: primary,
    onPrimary: onPrimary,
    primaryContainer: brandSoft,
    onPrimaryContainer: brandInk,
    secondary: original,
    onSecondary: contrastInkOn(original),
    secondaryContainer: originalSoft,
    onSecondaryContainer: originalInk,
    tertiary: you,
    onTertiary: onYou,
    tertiaryContainer: youSoft,
    onTertiaryContainer: youInk,
    error: danger,
    onError: onDanger,
    errorContainer: danger.withValues(alpha: 0.15),
    onErrorContainer: danger,
    surface: ground,
    onSurface: ink,
    onSurfaceVariant: ink2,
    surfaceDim: ground,
    surfaceBright: paper,
    surfaceContainerLowest: ground,
    surfaceContainerLow: sunk,
    surfaceContainer: sunk,
    surfaceContainerHigh: paper,
    surfaceContainerHighest: raised,
    outline: ink3,
    outlineVariant: line,
    inverseSurface: ink,
    onInverseSurface: ground,
    inversePrimary: brandInk,
    scrim: light ? AppColors.scrimLight : AppColors.scrimDark,
    shadow: Colors.black,
  );

  final baseTokens = EnjoyThemeTokens.build(cs);
  final radii = _resolveCornerRadii(palette.rounding);

  final vocabNew = Color.lerp(ground, primary, 0.28)!;
  final vocabLearning = Color.lerp(ground, primary, 0.52)!;
  final vocabReviewing = Color.lerp(ground, primary, 0.78)!;
  final vocabMastered = brandInk;

  final tokens = baseTokens.copyWith(
    glassTint: paper,
    glassBorder: line,
    gradientStart: ground,
    gradientEnd: ground,
    canvas: ground,
    card: paper,
    popover: raised,
    hairline: line,
    fill: sunk,
    textFaint: ink3,
    logoStart: original,
    logoEnd: you,
    ground: ground,
    paper: paper,
    raised: raised,
    sunk: sunk,
    line: line,
    ink: ink,
    ink2: ink2,
    ink3: ink3,
    shape: shape,
    tick: ink.withValues(alpha: 0.28),
    scrim: light ? AppColors.scrimLight : AppColors.scrimDark,
    video: light ? AppColors.videoLight : palette.darkerBackground,
    echoActive: you,
    blurActive: ink,
    scoreGood: scoreGood,
    scoreWarn: scoreWarn,
    scoreBad: danger,
    scoreGoodContainer: scoreGood.withValues(alpha: 0.16),
    scoreWarnContainer: scoreWarn.withValues(alpha: 0.16),
    scoreBadContainer: danger.withValues(alpha: 0.18),
    accentSoft: brandSoft,
    accentInk: brandInk,
    intelligenceInk: originalInk,
    echoInk: youInk,
    ccBadge: primary,
    original: original,
    originalInk: originalInk,
    originalSoft: originalSoft,
    originalLine: originalLine,
    you: you,
    youInk: youInk,
    youSoft: youSoft,
    youLine: youLine,
    onYou: onYou,
    brandInk: brandInk,
    brandSoft: brandSoft,
    primary: primary,
    onPrimary: onPrimary,
    danger: danger,
    vocabNew: vocabNew,
    vocabLearning: vocabLearning,
    vocabReviewing: vocabReviewing,
    vocabMastered: vocabMastered,
    radiusXs: radii.xs,
    radiusSm: radii.sm,
    radiusMd: radii.md,
    radiusLg: radii.lg,
    radiusXl: radii.xl,
    radius2xl: radii.xxl,
    radiusKeycap: radii.xs,
    radiusBadge: radii.xs,
    radiusSegmentThumb: radii.sm,
    radiusControl: radii.md,
    radiusTile: radii.md,
    radiusCard: radii.md,
    radiusCardLarge: radii.lg,
    radiusDialog: radii.lg,
    radiusSheet: radii.lg,
  );

  return (colorScheme: cs, tokens: tokens);
}

({double xs, double sm, double md, double lg, double xl, double xxl})
_resolveCornerRadii(int rounding) {
  if (rounding <= 0) {
    return (xs: 0, sm: 0, md: 0, lg: 0, xl: 0, xxl: 0);
  }
  final r = rounding.toDouble().clamp(0.0, 24.0);
  return (
    xs: math.min(4.0, r),
    sm: math.min(6.0, r),
    md: r,
    lg: math.min(r * 1.25, 24.0),
    xl: math.min(r * 1.25, 22.0),
    xxl: math.min(r * 1.5, 30.0),
  );
}
