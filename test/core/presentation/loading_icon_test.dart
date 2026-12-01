import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/app_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('LoadingIcon', () {
    testWidgets('renders indeterminate arc spinner and determinate arc', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(Brightness.light),
          home: const Scaffold(
            body: Column(
              children: [
                LoadingIcon(size: 20),
                LoadingIcon(size: 20, value: 0.5),
              ],
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byType(LoadingIcon), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    });

    testWidgets('pauses rotation when disableAnimations is enabled', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(Brightness.dark),
          home: const MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child: Scaffold(body: LoadingIcon()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(LoadingIcon), findsOneWidget);
    });
  });
}
