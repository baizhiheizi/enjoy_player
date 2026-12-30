import 'dart:math' as math;

import 'package:enjoy_player/core/theme/app_theme.dart';
import 'package:enjoy_player/core/theme/colors.dart';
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
  test(
    'dark ColorScheme onPrimary, onSecondary, onTertiary, and onError meet WCAG AA',
    () {
      final dark = AppColors.colorScheme(Brightness.dark);
      expect(
        _contrastRatio(dark.onPrimary, dark.primary),
        greaterThanOrEqualTo(4.5),
        reason: 'dark onPrimary must reach WCAG AA contrast against primary',
      );
      expect(
        _contrastRatio(dark.onSecondary, dark.secondary),
        greaterThanOrEqualTo(4.5),
        reason:
            'dark onSecondary must reach WCAG AA contrast against secondary',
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
    },
  );

  test(
    'light ColorScheme onPrimary, onSecondary, onTertiary, and onError meet WCAG AA',
    () {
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
    },
  );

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

  test('dark theme badgeTheme uses cs.onError foreground', () {
    final darkTheme = buildAppTheme(Brightness.dark);
    expect(darkTheme.badgeTheme.textColor, darkTheme.colorScheme.onError);
    expect(
      _contrastRatio(
        darkTheme.badgeTheme.textColor!,
        darkTheme.badgeTheme.backgroundColor!,
      ),
      greaterThanOrEqualTo(4.5),
    );
  });
}
