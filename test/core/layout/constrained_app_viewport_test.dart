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

  testWidgets(
    'does not depend on MediaQuery.sizeOf when constraints are bounded',
    (tester) async {
      final mediaSize = ValueNotifier<Size>(const Size(800, 600));
      addTearDown(mediaSize.dispose);
      final rebuilt = <Type>[];
      final previousCallback = debugOnRebuildDirtyWidget;
      debugOnRebuildDirtyWidget = (element, _) {
        rebuilt.add(element.widget.runtimeType);
      };
      addTearDown(() => debugOnRebuildDirtyWidget = previousCallback);

      await tester.pumpWidget(
        MaterialApp(
          home: ValueListenableBuilder<Size>(
            valueListenable: mediaSize,
            builder: (context, size, _) => MediaQuery(
              data: MediaQueryData(size: size),
              child: const Center(
                child: SizedBox(
                  width: 500,
                  height: 400,
                  child: ConstrainedAppViewport(
                    child: SizedBox.expand(key: childKey),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      rebuilt.clear();

      mediaSize.value = const Size(1000, 900);
      await tester.pump();

      expect(rebuilt, isNot(contains(LayoutBuilder)));
      expect(tester.getSize(find.byKey(childKey)), const Size(500, 400));
    },
  );

  testWidgets(
    'rebuilds for MediaQuery.sizeOf changes when maxHeight is unbounded',
    (tester) async {
      final mediaSize = ValueNotifier<Size>(const Size(800, 600));
      addTearDown(mediaSize.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: ValueListenableBuilder<Size>(
            valueListenable: mediaSize,
            builder: (context, size, _) => MediaQuery(
              data: MediaQueryData(size: size),
              child: const SingleChildScrollView(
                child: ConstrainedAppViewport(
                  child: SizedBox.expand(key: childKey),
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.getSize(find.byKey(childKey)), const Size(800, 600));

      mediaSize.value = const Size(800, 720);
      await tester.pump();
      expect(tester.getSize(find.byKey(childKey)), const Size(800, 720));
    },
  );
}
