import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/layout/constrained_app_viewport.dart';

void main() {
  const childKey = Key('child');

  testWidgets('passes host constraints through at or above the minimum width', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      const MaterialApp(
        home: ConstrainedAppViewport(child: SizedBox.expand(key: childKey)),
      ),
    );

    expect(find.byType(SingleChildScrollView), findsNothing);
    expect(tester.getSize(find.byKey(childKey)), const Size(800, 600));
  });

  testWidgets(
    'narrow windows scale down to keep minimum width without a root horizontal scroll trap',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(300, 600));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        const MaterialApp(
          home: ConstrainedAppViewport(child: SizedBox.expand(key: childKey)),
        ),
      );

      expect(find.byType(SingleChildScrollView), findsNothing);
      expect(find.byType(FittedBox), findsOneWidget);
      final childSize = tester.getSize(find.byKey(childKey));
      expect(childSize.width, kMinAppViewportWidth);
      expect(childSize.height, closeTo(720, 0.1));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'unbounded constraints fall back to the minimum width and MediaQuery height',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 600));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        const MaterialApp(
          home: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SingleChildScrollView(
              child: ConstrainedAppViewport(
                child: SizedBox.expand(key: childKey),
              ),
            ),
          ),
        ),
      );

      expect(
        tester.getSize(find.byKey(childKey)),
        const Size(kMinAppViewportWidth, 600),
      );
    },
  );
}
