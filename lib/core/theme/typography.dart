/// Typography tokens — **Duet** type system (ADR-0093).
///
/// - **Geist** for all UI (body, labels, buttons, nav) — crisp, neutral,
///   excellent tabular figures.
/// - **Literata** for editorial display titles (page heroes, hero numbers)
///   and transcript reading, weight 500 for display and 400 / 500 for
///   transcript lines.
/// - **Geist Mono** for timestamps, durations, and scores.
///
/// CJK falls back to installed platform faces (PingFang / YaHei / Noto CJK)
/// so Chinese UI renders natively without extra font downloads; Japanese
/// and Korean platform faces follow the same pattern (ADR-0115). Arabic
/// glyphs are absent from Geist/Literata, so the bundled Noto Sans Arabic /
/// Noto Naskh Arabic families are the Arabic fallbacks on every platform.
library;

import 'package:enjoy_player/core/theme/transcript_typography_tokens.dart';
import 'package:enjoy_player/core/theme/typography_fallbacks.dart';
import 'package:material_ui/material_ui.dart';

export 'transcript_typography_tokens.dart';
export 'typography_fallbacks.dart'
    show
        cjkSansFallbacksForLocale,
        cjkSerifFallbacksForLocale,
        displaySerifFallbacksForLocale,
        isZeroLetterSpacingLocale,
        kArabicSansFallbacks,
        kArabicSerifFallbacks,
        kCjkSansFallbacks,
        kCjkSerifFallbacks,
        kDisplaySerifFallbacks,
        kGeistFamily,
        kGeistMonoFamily,
        kLiterataFamily,
        kNotoNaskhArabicFamily,
        kNotoSansArabicFamily,
        kNotoSansFamily;

/// Returns `0` for cursive/RTL locales so tracking does not break ligatures.
double enjoyLetterSpacing(BuildContext context, double value) {
  final locale = Localizations.maybeLocaleOf(context);
  return isZeroLetterSpacingLocale(locale) ? 0 : value;
}

/// Editorial display style at an arbitrary [size] — for hero numbers and
/// one-off display moments outside the [TextTheme] scale.
///
/// Derived from the active theme's `displaySmall` (Literata under
/// [buildBaseTextTheme]) so widgets never fetch fonts themselves. Defaults
/// to the display weight 500.
TextStyle enjoyDisplayStyle(
  BuildContext context, {
  required double size,
  Color? color,
  double height = 1.05,
  double? letterSpacing,
}) {
  final base = Theme.of(context).textTheme.displaySmall ?? const TextStyle();
  final resolvedTracking = enjoyLetterSpacing(
    context,
    letterSpacing ?? -size * 0.018,
  );
  return base.copyWith(
    fontSize: size,
    fontWeight: FontWeight.w500,
    height: height,
    letterSpacing: resolvedTracking,
    color: color,
  );
}

/// Tabular mono numerals (Geist Mono under the Aurora theme) for timers,
/// durations, and scores. Derived from [TranscriptTypographyTokens.monoStyle]
/// when present so widgets never fetch fonts themselves.
TextStyle enjoyMonoStyle(
  BuildContext context, {
  double size = 12,
  FontWeight weight = FontWeight.w500,
  Color? color,
  double letterSpacing = 0,
  double? height,
}) {
  final base =
      Theme.of(context).extension<TranscriptTypographyTokens>()?.monoStyle ??
      const TextStyle();
  return base.copyWith(
    fontSize: size,
    fontWeight: weight,
    color: color,
    letterSpacing: letterSpacing,
    height: height,
    fontFeatures: const [FontFeature.tabularFigures()],
  );
}

/// Phonetic transcription style (bundled Noto Sans + UI script fallbacks) so
/// IPA glyphs render cleanly without tofu boxes across Craft, Speech DNA, and
/// Dictionary surfaces.
TextStyle enjoyIpaStyle(
  BuildContext context, {
  double size = 13,
  Color? color,
  FontWeight weight = FontWeight.w400,
  double? height,
}) {
  final locale = Localizations.maybeLocaleOf(context);
  return withUiFontFallbacks(
    TextStyle(
      fontFamily: kNotoSansFamily,
      fontFamilyFallback: const [kGeistFamily],
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: height,
      letterSpacing: 0,
    ),
    locale: locale,
  )!;
}

/// Builds the base [TextTheme]: Literata display + Geist UI.
///
/// When [locale] is provided, Arabic/RTL scripts receive `letterSpacing: 0`
/// to preserve cursive ligatures, and CJK fallbacks prioritize the locale's
/// native script faces.
TextTheme buildBaseTextTheme(
  TextTheme base,
  ColorScheme scheme, {
  Locale? locale,
}) {
  final ui = base.apply(
    fontFamily: kGeistFamily,
    bodyColor: scheme.onSurface,
    displayColor: scheme.onSurface,
  );
  final zeroTracking = isZeroLetterSpacingLocale(locale);
  double ls(double value) => zeroTracking ? 0 : value;

  return ui.copyWith(
    displayLarge: buildDisplayTextStyle(
      ui.displayLarge,
      size: 56,
      height: 1.0,
      letterSpacing: -1.2,
      locale: locale,
    ),
    displayMedium: buildDisplayTextStyle(
      ui.displayMedium,
      size: 44,
      height: 1.04,
      letterSpacing: -0.9,
      locale: locale,
    ),
    displaySmall: buildDisplayTextStyle(
      ui.displaySmall,
      size: 38,
      height: 1.08,
      letterSpacing: -0.7,
      locale: locale,
    ),
    headlineLarge: buildDisplayTextStyle(
      ui.headlineLarge,
      size: 30,
      height: 1.12,
      letterSpacing: -0.5,
      locale: locale,
    ),
    headlineMedium: withUiFontFallbacks(
      ui.headlineMedium?.copyWith(
        fontSize: 21,
        fontWeight: FontWeight.w600,
        height: 1.22,
        letterSpacing: ls(-0.45),
      ),
      locale: locale,
    ),
    headlineSmall: withUiFontFallbacks(
      ui.headlineSmall?.copyWith(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        letterSpacing: ls(-0.3),
        height: 1.28,
      ),
      locale: locale,
    ),
    titleLarge: withUiFontFallbacks(
      ui.titleLarge?.copyWith(
        fontSize: 17,
        fontWeight: FontWeight.w600,
        letterSpacing: ls(-0.25),
        height: 1.3,
      ),
      locale: locale,
    ),
    titleMedium: withUiFontFallbacks(
      ui.titleMedium?.copyWith(
        fontSize: 15,
        fontWeight: FontWeight.w500,
        letterSpacing: ls(-0.15),
        height: 1.35,
      ),
      locale: locale,
    ),
    titleSmall: withUiFontFallbacks(
      ui.titleSmall?.copyWith(
        fontSize: 13.5,
        fontWeight: FontWeight.w600,
        letterSpacing: ls(-0.05),
        height: 1.35,
      ),
      locale: locale,
    ),
    bodyLarge: withUiFontFallbacks(
      ui.bodyLarge?.copyWith(
        fontSize: 15.5,
        fontWeight: FontWeight.w400,
        letterSpacing: ls(-0.1),
        height: 1.55,
      ),
      locale: locale,
    ),
    bodyMedium: withUiFontFallbacks(
      ui.bodyMedium?.copyWith(
        fontSize: 14.5,
        fontWeight: FontWeight.w400,
        letterSpacing: ls(-0.05),
        height: 1.55,
      ),
      locale: locale,
    ),
    bodySmall: withUiFontFallbacks(
      ui.bodySmall?.copyWith(
        fontSize: 12.5,
        fontWeight: FontWeight.w400,
        letterSpacing: 0,
        height: 1.45,
      ),
      locale: locale,
    ),
    labelLarge: withUiFontFallbacks(
      ui.labelLarge?.copyWith(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        letterSpacing: ls(-0.1),
      ),
      locale: locale,
    ),
    labelMedium: withUiFontFallbacks(
      ui.labelMedium?.copyWith(
        fontSize: 12.5,
        fontWeight: FontWeight.w500,
        letterSpacing: 0,
      ),
      locale: locale,
    ),
    labelSmall: withUiFontFallbacks(
      ui.labelSmall?.copyWith(
        fontSize: 11.5,
        fontWeight: FontWeight.w500,
        letterSpacing: ls(0.1),
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
      locale: locale,
    ),
  );
}
