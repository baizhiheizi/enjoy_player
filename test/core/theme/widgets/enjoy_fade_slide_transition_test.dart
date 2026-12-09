import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:enjoy_player/core/theme/widgets/enjoy_fade_slide_transition.dart';

const Key _childKey = ValueKey<String>('transition-child');

Widget _harness(
  Animation<double> animation, {
  Offset? begin,
  Curve slideCurve = Curves.easeOutCubic,
  Curve fadeCurve = Curves.easeOutCubic,
  bool fade = true,
}) {
  return Directionality(
    textDirection: TextDirection.ltr,
    child: enjoyFadeSlideTransition(
      animation,
      const SizedBox(key: _childKey),
      begin: begin,
      slideCurve: slideCurve,
      fadeCurve: fadeCurve,
      fade: fade,
    ),
  );
}

FadeTransition _fade(WidgetTester tester) =>
    tester.widget<FadeTransition>(find.byType(FadeTransition));

SlideTransition _slide(WidgetTester tester) =>
    tester.widget<SlideTransition>(find.byType(SlideTransition));

void main() {
  testWidgets('fades the child and glides it from the begin offset', (
    tester,
  ) async {
    await tester.pumpWidget(
      _harness(
        const AlwaysStoppedAnimation<double>(0.5),
        begin: const Offset(0, 0.02),
      ),
    );

    final curved = Curves.easeOutCubic.transform(0.5);
    expect(_fade(tester).opacity.value, closeTo(curved, 1e-9));
    expect(_slide(tester).position.value.dx, closeTo(0, 1e-9));
    expect(
      _slide(tester).position.value.dy,
      closeTo(0.02 * (1 - curved), 1e-9),
    );
    expect(find.byKey(_childKey), findsOneWidget);
  });

  testWidgets('nests the fade outside the slide', (tester) async {
    await tester.pumpWidget(
      _harness(
        const AlwaysStoppedAnimation<double>(0.5),
        begin: const Offset(0, 0.02),
      ),
    );

    expect(
      find.ancestor(
        of: find.byType(SlideTransition),
        matching: find.byType(FadeTransition),
      ),
      findsOneWidget,
    );
    expect(
      find.ancestor(
        of: find.byKey(_childKey),
        matching: find.byType(SlideTransition),
      ),
      findsOneWidget,
    );
  });

  testWidgets('each effect uses its own curve', (tester) async {
    await tester.pumpWidget(
      _harness(
        const AlwaysStoppedAnimation<double>(0.5),
        begin: const Offset(0, 0.08),
        slideCurve: Curves.easeIn,
        fadeCurve: Curves.easeOut,
      ),
    );

    expect(
      _fade(tester).opacity.value,
      closeTo(Curves.easeOut.transform(0.5), 1e-9),
    );
    expect(
      _slide(tester).position.value.dy,
      closeTo(0.08 * (1 - Curves.easeIn.transform(0.5)), 1e-9),
    );
  });

  testWidgets('an uncurved fade tracks the parent animation exactly', (
    tester,
  ) async {
    for (final t in <double>[0, 0.25, 0.5, 0.75, 1]) {
      await tester.pumpWidget(
        _harness(
          AlwaysStoppedAnimation<double>(t),
          begin: const Offset(0, 0.08),
          fadeCurve: Curves.linear,
        ),
      );

      expect(_fade(tester).opacity.value, t, reason: 't=$t');
    }
  });

  testWidgets('keeps the slide out when no begin offset is given', (
    tester,
  ) async {
    await tester.pumpWidget(
      _harness(const AlwaysStoppedAnimation<double>(0.5)),
    );

    expect(find.byType(SlideTransition), findsNothing);
    expect(find.byType(FadeTransition), findsOneWidget);
    expect(find.byKey(_childKey), findsOneWidget);
  });

  testWidgets('keeps the fade out when fade is false', (tester) async {
    await tester.pumpWidget(
      _harness(
        const AlwaysStoppedAnimation<double>(0.5),
        begin: const Offset(1, 0),
        fade: false,
      ),
    );

    expect(find.byType(FadeTransition), findsNothing);
    expect(find.byType(SlideTransition), findsOneWidget);
  });

  testWidgets('returns the child untouched when neither effect is requested', (
    tester,
  ) async {
    await tester.pumpWidget(
      _harness(const AlwaysStoppedAnimation<double>(0.5), fade: false),
    );

    expect(find.byType(FadeTransition), findsNothing);
    expect(find.byType(SlideTransition), findsNothing);
    expect(find.byKey(_childKey), findsOneWidget);
  });

  testWidgets('tracks the parent animation across the whole timeline', (
    tester,
  ) async {
    for (final t in <double>[0, 0.25, 0.5, 0.75, 1]) {
      await tester.pumpWidget(
        _harness(
          AlwaysStoppedAnimation<double>(t),
          begin: const Offset(0, 0.02),
        ),
      );

      final curved = Curves.easeOutCubic.transform(t);
      expect(
        _fade(tester).opacity.value,
        closeTo(curved, 1e-9),
        reason: 't=$t',
      );
      expect(
        _slide(tester).position.value.dy,
        closeTo(0.02 * (1 - curved), 1e-9),
        reason: 't=$t',
      );
    }
  });
}
