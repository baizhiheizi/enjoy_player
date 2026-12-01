import 'package:enjoy_player/core/theme/app_theme.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_option_row.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _host(Widget child) {
  return MaterialApp(
    theme: buildAppTheme(Brightness.light),
    home: Scaffold(body: Center(child: child)),
  );
}

void main() {
  group('EnjoyOptionRow', () {
    testWidgets('renders title, subtitle, and checkmark when selected', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        _host(
          EnjoyOptionRow(
            title: '1.25×',
            subtitle: 'Slightly faster',
            selected: true,
            onTap: () => taps++,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('1.25×'), findsOneWidget);
      expect(find.text('Slightly faster'), findsOneWidget);
      expect(find.byIcon(EnjoyIcons.check), findsOneWidget);

      await tester.tap(find.byType(EnjoyOptionRow));
      await tester.pumpAndSettle();
      expect(taps, 1);
    });

    testWidgets('suppresses checkmark when showSelectedCheck is false', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          EnjoyOptionRow(
            title: 'Delete',
            destructive: true,
            selected: true,
            showSelectedCheck: false,
            onTap: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byIcon(EnjoyIcons.check), findsNothing);
    });
  });
}
