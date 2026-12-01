import 'package:enjoy_player/core/theme/app_theme.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_dropdown_field.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _host(Widget child) {
  return MaterialApp(
    theme: buildAppTheme(Brightness.light),
    home: Scaffold(
      body: Padding(padding: const EdgeInsets.all(24), child: child),
    ),
  );
}

void main() {
  group('EnjoyDropdownField', () {
    testWidgets('renders label, helper, and lets the user pick an item', (
      tester,
    ) async {
      var selected = 'en';
      await tester.pumpWidget(
        _host(
          StatefulBuilder(
            builder: (context, setState) => EnjoyDropdownField<String>(
              label: 'Display language',
              helperText: 'Applies across menus',
              value: selected,
              items: const [('en', 'English'), ('zh-CN', '中文（简体）')],
              onChanged: (v) => setState(() => selected = v),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Display language'), findsOneWidget);
      expect(find.text('Applies across menus'), findsOneWidget);
      expect(find.text('English'), findsOneWidget);

      await tester.tap(find.text('English'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('中文（简体）').last);
      await tester.pumpAndSettle();
      expect(selected, 'zh-CN');
    });
  });
}
