import 'package:enjoy_player/core/theme/app_theme.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_switch.dart';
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
  group('EnjoySwitch', () {
    testWidgets('toggles when tapped', (tester) async {
      var value = false;
      await tester.pumpWidget(
        _host(
          StatefulBuilder(
            builder: (context, setState) => EnjoySwitch(
              value: value,
              onChanged: (next) => setState(() => value = next),
            ),
          ),
        ),
      );

      await tester.tap(find.byType(EnjoySwitch));
      await tester.pumpAndSettle();
      expect(value, isTrue);

      await tester.tap(find.byType(EnjoySwitch));
      await tester.pumpAndSettle();
      expect(value, isFalse);
    });

    testWidgets('does not fire when disabled', (tester) async {
      await tester.pumpWidget(
        _host(const EnjoySwitch(value: false, onChanged: null)),
      );
      await tester.tap(find.byType(EnjoySwitch));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('activates via keyboard Space when focused', (tester) async {
      var value = false;
      await tester.pumpWidget(
        _host(EnjoySwitch(value: value, onChanged: (next) => value = next)),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      final track = tester.widget<AnimatedContainer>(
        find
            .descendant(
              of: find.byType(EnjoySwitch),
              matching: find.byType(AnimatedContainer),
            )
            .first,
      );
      final tokens = EnjoyThemeTokens.of(
        tester.element(find.byType(EnjoySwitch)),
      );
      final border =
          (track.decoration! as ShapeDecoration).shape as StadiumBorder;
      expect(border.side.width, tokens.focusRingWidth);
      expect(border.side.color, tokens.brandInk.withValues(alpha: 0.85));

      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expect(value, isTrue);
    });
  });
}
