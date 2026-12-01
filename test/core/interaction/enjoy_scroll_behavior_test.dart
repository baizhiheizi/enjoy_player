import 'package:enjoy_player/core/interaction/enjoy_scroll_behavior.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('EnjoyScrollBehavior', () {
    test('supports touch, mouse, trackpad, and stylus drag devices', () {
      const behavior = EnjoyScrollBehavior();
      expect(
        behavior.dragDevices,
        equals(const {
          PointerDeviceKind.touch,
          PointerDeviceKind.mouse,
          PointerDeviceKind.trackpad,
          PointerDeviceKind.stylus,
        }),
      );
    });

    testWidgets(
      'suppresses Android stretching and glowing overscroll indicators',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            scrollBehavior: const EnjoyScrollBehavior(),
            home: Scaffold(
              body: ListView.builder(
                itemCount: 30,
                itemBuilder: (_, i) => SizedBox(height: 60, child: Text('$i')),
              ),
            ),
          ),
        );

        expect(find.byType(StretchingOverscrollIndicator), findsNothing);
        expect(find.byType(GlowingOverscrollIndicator), findsNothing);
      },
    );

    testWidgets(
      'uses bouncing physics on Apple platforms and clamping on others',
      (tester) async {
        const behavior = EnjoyScrollBehavior();
        late ScrollPhysics iosPhysics;
        late ScrollPhysics androidPhysics;

        await tester.pumpWidget(
          Theme(
            data: ThemeData(platform: TargetPlatform.iOS),
            child: Builder(
              builder: (context) {
                iosPhysics = behavior.getScrollPhysics(context);
                return const SizedBox.shrink();
              },
            ),
          ),
        );
        expect(iosPhysics, isA<BouncingScrollPhysics>());

        await tester.pumpWidget(
          Theme(
            data: ThemeData(platform: TargetPlatform.android),
            child: Builder(
              builder: (context) {
                androidPhysics = behavior.getScrollPhysics(context);
                return const SizedBox.shrink();
              },
            ),
          ),
        );
        expect(androidPhysics, isA<ClampingScrollPhysics>());
      },
    );
  });
}
