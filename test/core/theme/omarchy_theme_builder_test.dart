import 'dart:math' as math;

import 'package:enjoy_player/core/theme/app_theme.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/omarchy_palette.dart';
import 'package:enjoy_player/core/theme/omarchy_theme_builder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

double _contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final lighter = math.max(la, lb);
  final darker = math.min(la, lb);
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  group('buildOmarchySchemeAndTokens', () {
    test('maintains accessible contrast on bright yellow and Nord accents', () {
      final yellowAccentPalette = parseOmarchyColorsToml('''
mode = "dark"
background = "#0e0e10"
foreground = "#e6e6e9"
accent = "#FFD60A"
''')!;
      final yellowBuilt = buildOmarchySchemeAndTokens(yellowAccentPalette);
      expect(
        _contrastRatio(
          yellowBuilt.colorScheme.onPrimary,
          yellowBuilt.colorScheme.primary,
        ),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(yellowBuilt.tokens.ink, yellowBuilt.tokens.ground),
        greaterThanOrEqualTo(7.0),
      );

      final nordPalette = parseOmarchyColorsToml('''
mode = "dark"
background = "#2e3440"
foreground = "#d8dee9"
accent = "#81a1c1"
blue = "#81a1c1"
magenta = "#b48ead"
red = "#bf616a"
green = "#a3be8c"
orange = "#d5967a"
''')!;
      final nordBuilt = buildOmarchySchemeAndTokens(nordPalette);
      expect(
        _contrastRatio(
          nordBuilt.colorScheme.onPrimary,
          nordBuilt.colorScheme.primary,
        ),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(nordBuilt.tokens.brandInk, nordBuilt.tokens.ground),
        greaterThanOrEqualTo(4.2),
      );
    });

    test(
      'maps sharp rounding=0 and rounded rounding=8 while keeping pills',
      () {
        final base = parseOmarchyColorsToml('''
mode = "dark"
background = "#2e3440"
foreground = "#d8dee9"
accent = "#81a1c1"
''')!;

        final sharp = buildOmarchySchemeAndTokens(base.copyWith(rounding: 0));
        expect(sharp.tokens.radiusXs, 0);
        expect(sharp.tokens.radiusSm, 0);
        expect(sharp.tokens.radiusMd, 0);
        expect(sharp.tokens.radiusCard, 0);
        expect(sharp.tokens.radiusDialog, 0);
        expect(sharp.tokens.radiusFull, 999);

        final rounded = buildOmarchySchemeAndTokens(base.copyWith(rounding: 8));
        expect(rounded.tokens.radiusXs, 4);
        expect(rounded.tokens.radiusSm, 6);
        expect(rounded.tokens.radiusMd, 8);
        expect(rounded.tokens.radiusCard, 8);
        expect(
          rounded.tokens.radiusDialog,
          lessThanOrEqualTo(rounded.tokens.radiusXl),
        );
        expect(rounded.tokens.radiusFull, 999);

        final large = buildOmarchySchemeAndTokens(base.copyWith(rounding: 24));
        expect(large.tokens.radiusLg, lessThanOrEqualTo(large.tokens.radiusXl));
        expect(
          large.tokens.radiusXl,
          lessThanOrEqualTo(large.tokens.radius2xl),
        );
      },
    );
  });

  group('buildOmarchyAppTheme', () {
    test('caches identical palettes and rebuilds on palette changes', () {
      final nord = parseOmarchyColorsToml('''
mode = "dark"
background = "#2e3440"
foreground = "#d8dee9"
accent = "#81a1c1"
''', rounding: 0)!;
      final themeA = buildOmarchyAppTheme(nord);
      final themeB = buildOmarchyAppTheme(nord.copyWith());
      final themeC = buildOmarchyAppTheme(nord.copyWith(rounding: 10));

      expect(identical(themeA, themeB), isTrue);
      expect(identical(themeA, themeC), isFalse);
      expect(themeC.extension<EnjoyThemeTokens>()!.radiusCard, 10);
    });
  });
}
