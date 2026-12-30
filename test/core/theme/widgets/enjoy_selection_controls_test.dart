import 'package:enjoy_player/core/theme/app_theme.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_selection_controls.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _host(Widget child) {
  return MaterialApp(
    theme: buildAppTheme(Brightness.light),
    home: Scaffold(body: Center(child: child)),
  );
}

void main() {
  group('EnjoyCheckbox', () {
    testWidgets('toggles when tapped', (tester) async {
      var value = false;
      await tester.pumpWidget(
        _host(
          StatefulBuilder(
            builder: (context, setState) => EnjoyCheckbox(
              value: value,
              onChanged: (next) => setState(() => value = next),
            ),
          ),
        ),
      );

      await tester.tap(find.byType(EnjoyCheckbox));
      await tester.pumpAndSettle();
      expect(value, isTrue);
    });

    testWidgets('shows keyboard focus and activates with Space', (
      tester,
    ) async {
      var value = false;
      await tester.pumpWidget(
        _host(EnjoyCheckbox(value: value, onChanged: (next) => value = next)),
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();

      final checkbox = find.byType(EnjoyCheckbox);
      final box = tester.widget<AnimatedContainer>(
        find.descendant(of: checkbox, matching: find.byType(AnimatedContainer)),
      );
      final tokens = EnjoyThemeTokens.of(tester.element(checkbox));
      final border =
          (box.decoration! as ShapeDecoration).shape
              as RoundedSuperellipseBorder;
      expect(border.side.width, tokens.focusRingWidth);
      expect(border.side.color, tokens.brandInk);

      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expect(value, isTrue);
    });

    testWidgets('ignores taps when disabled', (tester) async {
      await tester.pumpWidget(
        _host(const EnjoyCheckbox(value: false, onChanged: null)),
      );
      await tester.tap(find.byType(EnjoyCheckbox));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('exposes at least a 44x44 touch target', (tester) async {
      await tester.pumpWidget(
        _host(EnjoyCheckbox(value: false, onChanged: (_) {})),
      );
      final size = tester.getSize(find.byType(EnjoyCheckbox));
      expect(size.width, greaterThanOrEqualTo(44));
      expect(size.height, greaterThanOrEqualTo(44));
    });
  });

  group('EnjoyRadioDot', () {
    testWidgets('renders selected and unselected states', (tester) async {
      await tester.pumpWidget(
        _host(
          const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              EnjoyRadioDot(selected: true),
              EnjoyRadioDot(selected: false),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(EnjoyRadioDot), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    });
  });
}
