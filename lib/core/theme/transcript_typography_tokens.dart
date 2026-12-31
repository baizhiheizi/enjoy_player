/// Theme extension carrying typography styles for transcript reading.
library;

import 'package:enjoy_player/core/theme/typography_fallbacks.dart';
import 'package:material_ui/material_ui.dart';

/// Theme extension carrying Source Serif 4 styles for transcript reading.
@immutable
class TranscriptTypographyTokens
    extends ThemeExtension<TranscriptTypographyTokens> {
  const TranscriptTypographyTokens({
    required this.useSerif,
    required this.bodyStyle,
    required this.secondaryStyle,
    required this.timestampStyle,
    this.monoStyle = const TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w500,
      letterSpacing: 0.15,
      fontFamily: 'monospace',
      fontFeatures: [FontFeature.tabularFigures()],
    ),
    this.displaySerifStyle = const TextStyle(
      fontSize: 30,
      fontWeight: FontWeight.w500,
      letterSpacing: -0.5,
      fontFamily: 'serif',
    ),
  });

  final bool useSerif;
  final TextStyle bodyStyle;
  final TextStyle secondaryStyle;
  final TextStyle timestampStyle;

  /// Monospace / numeric style for timers, durations, scores, and badges.
  final TextStyle monoStyle;

  /// Editorial serif display style for hero & screen titles.
  final TextStyle displaySerifStyle;

  static TranscriptTypographyTokens of(BuildContext context) {
    return Theme.of(context).extension<TranscriptTypographyTokens>() ??
        _fallback(Theme.of(context).textTheme, Theme.of(context).colorScheme);
  }

  static TranscriptTypographyTokens build({
    required bool useSerif,
    required TextTheme base,
    required ColorScheme scheme,
  }) {
    if (useSerif) {
      return TranscriptTypographyTokens(
        useSerif: true,
        bodyStyle: withTranscriptScriptFallbacks(
          (base.bodyLarge ?? const TextStyle()).copyWith(
            fontFamily: kLiterataFamily,
            fontSize: 17,
            fontWeight: FontWeight.w400,
            height: 1.65,
            letterSpacing: 0.01,
            color: scheme.onSurface,
          ),
          serif: true,
        ),
        secondaryStyle: withTranscriptScriptFallbacks(
          TextStyle(
            fontFamily: kNotoSansFamily,
            fontSize: 14,
            fontWeight: FontWeight.w400,
            height: 1.55,
            letterSpacing: 0.02,
            color: scheme.onSurfaceVariant.withValues(alpha: 0.88),
          ),
          serif: false,
        ),
        timestampStyle: TextStyle(
          fontFamily: kGeistMonoFamily,
          fontSize: 12,
          fontWeight: FontWeight.w500,
          letterSpacing: 0.1,
          fontFeatures: const [FontFeature.tabularFigures()],
          color: scheme.onSurfaceVariant.withValues(alpha: 0.72),
        ),
        monoStyle: withTranscriptScriptFallbacks(
          TextStyle(
            fontFamily: kGeistMonoFamily,
            fontSize: 13,
            fontWeight: FontWeight.w500,
            letterSpacing: 0.15,
            color: scheme.onSurface,
          ),
          serif: false,
        ),
        displaySerifStyle: buildDisplayTextStyle(
          null,
          size: 32,
          height: 1.05,
          letterSpacing: -0.6,
        ).copyWith(color: scheme.onSurface),
      );
    }
    return _fallback(base, scheme);
  }

  static TranscriptTypographyTokens _fallback(
    TextTheme base,
    ColorScheme scheme,
  ) {
    return TranscriptTypographyTokens(
      useSerif: false,
      bodyStyle: withTranscriptScriptFallbacks(
        (base.bodyLarge ?? const TextStyle()).copyWith(
          fontSize: 16,
          height: 1.6,
          color: scheme.onSurface,
        ),
        serif: false,
      ),
      secondaryStyle: withTranscriptScriptFallbacks(
        TextStyle(
          fontFamily: kNotoSansFamily,
          fontSize: 13.5,
          fontWeight: FontWeight.w400,
          height: 1.55,
          letterSpacing: 0.02,
          color: scheme.onSurfaceVariant.withValues(alpha: 0.88),
        ),
        serif: false,
      ),
      timestampStyle: TextStyle(
        fontFamily: kGeistMonoFamily,
        fontSize: 12,
        fontWeight: FontWeight.w500,
        fontFeatures: const [FontFeature.tabularFigures()],
        color: scheme.onSurfaceVariant.withValues(alpha: 0.72),
      ),
      monoStyle: withTranscriptScriptFallbacks(
        TextStyle(
          fontFamily: kGeistMonoFamily,
          fontSize: 13,
          fontWeight: FontWeight.w500,
          letterSpacing: 0.15,
          fontFeatures: const [FontFeature.tabularFigures()],
          color: scheme.onSurface,
        ),
        serif: false,
      ),
      displaySerifStyle: buildDisplayTextStyle(
        null,
        size: 32,
        height: 1.05,
        letterSpacing: -0.6,
      ).copyWith(color: scheme.onSurface),
    );
  }

  /// The Clean transcript typeface: the same sizes on Geist instead of
  /// Literata.
  TranscriptTypographyTokens clean() => copyWith(
    useSerif: false,
    bodyStyle: withTranscriptScriptFallbacks(
      bodyStyle.copyWith(fontFamily: kGeistFamily),
      serif: false,
    ),
  );

  @override
  TranscriptTypographyTokens copyWith({
    bool? useSerif,
    TextStyle? bodyStyle,
    TextStyle? secondaryStyle,
    TextStyle? timestampStyle,
    TextStyle? monoStyle,
    TextStyle? displaySerifStyle,
  }) {
    return TranscriptTypographyTokens(
      useSerif: useSerif ?? this.useSerif,
      bodyStyle: bodyStyle ?? this.bodyStyle,
      secondaryStyle: secondaryStyle ?? this.secondaryStyle,
      timestampStyle: timestampStyle ?? this.timestampStyle,
      monoStyle: monoStyle ?? this.monoStyle,
      displaySerifStyle: displaySerifStyle ?? this.displaySerifStyle,
    );
  }

  @override
  TranscriptTypographyTokens lerp(
    covariant ThemeExtension<TranscriptTypographyTokens>? other,
    double t,
  ) {
    if (other is! TranscriptTypographyTokens) return this;
    return TranscriptTypographyTokens(
      useSerif: t < 0.5 ? useSerif : other.useSerif,
      bodyStyle: TextStyle.lerp(bodyStyle, other.bodyStyle, t)!,
      secondaryStyle: TextStyle.lerp(secondaryStyle, other.secondaryStyle, t)!,
      timestampStyle: TextStyle.lerp(timestampStyle, other.timestampStyle, t)!,
      monoStyle: TextStyle.lerp(monoStyle, other.monoStyle, t)!,
      displaySerifStyle: TextStyle.lerp(
        displaySerifStyle,
        other.displaySerifStyle,
        t,
      )!,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is TranscriptTypographyTokens &&
            runtimeType == other.runtimeType &&
            useSerif == other.useSerif &&
            bodyStyle == other.bodyStyle &&
            secondaryStyle == other.secondaryStyle &&
            timestampStyle == other.timestampStyle &&
            monoStyle == other.monoStyle &&
            displaySerifStyle == other.displaySerifStyle;
  }

  @override
  int get hashCode => Object.hash(
    useSerif,
    bodyStyle,
    secondaryStyle,
    timestampStyle,
    monoStyle,
    displaySerifStyle,
  );
}
