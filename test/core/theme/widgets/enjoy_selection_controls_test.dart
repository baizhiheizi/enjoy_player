import 'package:enjoy_player/core/theme/app_theme.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_selection_controls.dart';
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

    testWidgets('ignores taps when disabled', (tester) async {
      await tester.pumpWidget(
        _host(const EnjoyCheckbox(value: false, onChanged: null)),
      );
      await tester.tap(find.byType(EnjoyCheckbox));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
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
