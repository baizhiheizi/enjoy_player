import 'dart:math' as math;

import 'package:enjoy_player/core/theme/app_theme.dart';
import 'package:enjoy_player/core/theme/colors.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_selection_controls.dart';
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
  test('dark ColorScheme onPrimary, onSecondary, onTertiary, and onError meet WCAG AA', () {
    final dark = AppColors.colorScheme(Brightness.dark);
    expect(
      _contrastRatio(dark.onPrimary, dark.primary),
      greaterThanOrEqualTo(4.5),
      reason: 'dark onPrimary must reach WCAG AA contrast against primary',
    );
    expect(
      _contrastRatio(dark.onSecondary, dark.secondary),
      greaterThanOrEqualTo(4.5),
      reason: 'dark onSecondary must reach WCAG AA contrast against secondary',
    );
    expect(
      _contrastRatio(dark.onTertiary, dark.tertiary),
      greaterThanOrEqualTo(4.5),
      reason: 'dark onTertiary must reach WCAG AA contrast against tertiary',
    );
    expect(
      _contrastRatio(dark.onError, dark.error),
      greaterThanOrEqualTo(4.5),
      reason: 'dark onError must reach WCAG AA contrast against error',
    );
  });

  test('light ColorScheme onPrimary, onSecondary, onTertiary, and onError meet WCAG AA', () {
    final light = AppColors.colorScheme(Brightness.light);
    expect(
      _contrastRatio(light.onPrimary, light.primary),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      _contrastRatio(light.onSecondary, light.secondary),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      _contrastRatio(light.onTertiary, light.tertiary),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      _contrastRatio(light.onError, light.error),
      greaterThanOrEqualTo(4.5),
    );
  });

  testWidgets('dark theme EnjoyCheckbox check icon uses cs.onPrimary', (
    tester,
  ) async {
    final darkTheme = buildAppTheme(Brightness.dark);
    await tester.pumpWidget(
      MaterialApp(
        theme: darkTheme,
        home: Scaffold(
          body: Center(child: EnjoyCheckbox(value: true, onChanged: (_) {})),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final icon = tester.widget<Icon>(
      find.descendant(
        of: find.byType(EnjoyCheckbox),
        matching: find.byType(Icon),
      ),
    );
    expect(icon.color, darkTheme.colorScheme.onPrimary);
    expect(
      _contrastRatio(icon.color!, darkTheme.colorScheme.primary),
      greaterThanOrEqualTo(4.5),
    );
  });

  test('dark theme error and onError meet WCAG AA', () {
    final darkTheme = buildAppTheme(Brightness.dark);
    final cs = darkTheme.colorScheme;
    expect(_contrastRatio(cs.onError, cs.error), greaterThanOrEqualTo(4.5));
  });

  test(
    'SnackBar actionTextColor and closeIconColor meet WCAG AA in both themes',
    () {
      for (final brightness in Brightness.values) {
        final theme = buildAppTheme(brightness);
        final sb = theme.snackBarTheme;
        expect(
          _contrastRatio(sb.actionTextColor!, sb.backgroundColor!),
          greaterThanOrEqualTo(4.5),
          reason: '${brightness.name} SnackBar actionTextColor on background',
        );
        expect(
          _contrastRatio(sb.closeIconColor!, sb.backgroundColor!),
          greaterThanOrEqualTo(4.5),
          reason: '${brightness.name} SnackBar closeIconColor on background',
        );
      }
    },
  );

  test('scoreGood and scoreWarn meet WCAG AA on paper, ground, and sunk', () {
    for (final brightness in Brightness.values) {
      final t = EnjoyThemeTokens.build(AppColors.colorScheme(brightness));
      for (final surface in [t.paper, t.ground, t.sunk]) {
        expect(
          _contrastRatio(t.scoreGood, surface),
          greaterThanOrEqualTo(4.5),
          reason: '${brightness.name} scoreGood against $surface',
        );
        expect(
          _contrastRatio(t.scoreWarn, surface),
          greaterThanOrEqualTo(4.5),
          reason: '${brightness.name} scoreWarn against $surface',
        );
      }
    }
  });

  test('vocab status swatches meet >= 3:1 UI contrast on paper and sunk', () {
    for (final brightness in Brightness.values) {
      final t = EnjoyThemeTokens.build(AppColors.colorScheme(brightness));
      final swatches = [
        t.vocabNew,
        t.vocabLearning,
        t.vocabReviewing,
        t.vocabMastered,
      ];
      for (final swatch in swatches) {
        expect(
          _contrastRatio(swatch, t.paper),
          greaterThanOrEqualTo(3.0),
          reason: '${brightness.name} swatch $swatch against paper',
        );
        expect(
          _contrastRatio(swatch, t.sunk),
          greaterThanOrEqualTo(3.0),
          reason: '${brightness.name} swatch $swatch against sunk',
        );
      }
    }
  });

  test('slider thumb fill avoids glaring white in dark theme', () {
    final lightTheme = buildAppTheme(Brightness.light);
    final darkTheme = buildAppTheme(Brightness.dark);
    final darkTokens = darkTheme.extension<EnjoyThemeTokens>()!;

    expect(lightTheme.sliderTheme.thumbColor, Colors.white);
    expect(darkTheme.sliderTheme.thumbColor, darkTokens.raised);
    final darkPaints = debugSliderThumbCachedPaints(
      darkTheme.sliderTheme.thumbShape,
    )!;
    expect(darkPaints[1].color.toARGB32(), darkTokens.raised.toARGB32());
  });
}
