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
    'narrow windows clamp to the minimum width and scroll horizontally',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(300, 600));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        const MaterialApp(
          home: ConstrainedAppViewport(child: SizedBox.expand(key: childKey)),
        ),
      );

      final scroll = tester.widget<SingleChildScrollView>(
        find.byType(SingleChildScrollView),
      );
      expect(scroll.scrollDirection, Axis.horizontal);
      expect(
        tester.getSize(find.byKey(childKey)),
        const Size(kMinAppViewportWidth, 600),
      );

      final before = tester.getTopLeft(find.byKey(childKey));
      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(-120, 0),
      );
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.byKey(childKey)).dx, lessThan(before.dx));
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
