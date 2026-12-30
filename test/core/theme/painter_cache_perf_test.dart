import 'dart:ui' as ui;

import 'package:enjoy_player/core/theme/app_theme.dart';
import 'package:enjoy_player/core/theme/generative_media_cover.dart';
import 'package:enjoy_player/core/theme/widgets/skeleton.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'Slider thumb shape reuses identical Paint instances across repaints',
    (tester) async {
      final theme = buildAppTheme(Brightness.light);
      var sliderValue = 0.2;
      late StateSetter setSliderState;

      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                setSliderState = setState;
                return Slider(value: sliderValue, onChanged: (_) {});
              },
            ),
          ),
        ),
      );

      final shape1 = theme.sliderTheme.thumbShape;
      final paints1 = debugSliderThumbCachedPaints(shape1)!;
      expect(paints1, hasLength(4));

      setSliderState(() => sliderValue = 0.8);
      await tester.pump();

      final shape2 = SliderTheme.of(
        tester.element(find.byType(Slider)),
      ).thumbShape;
      final paints2 = debugSliderThumbCachedPaints(shape2)!;
      expect(identical(shape1, shape2), isTrue);
      for (var i = 0; i < paints1.length; i++) {
        expect(identical(paints1[i], paints2[i]), isTrue);
      }
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Skeleton shimmer reuses identical painter and Paint across frames',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: Skeleton(width: 120, height: 16)),
        ),
      );
      await tester.pump(const Duration(milliseconds: 16));

      final cp1 = tester.widget<CustomPaint>(
        find.descendant(
          of: find.byType(Skeleton),
          matching: find.byType(CustomPaint),
        ),
      );
      final painter1 = cp1.painter!;
      final paint1 = debugShimmerPainterPaint(painter1)!;

      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }

      final cp2 = tester.widget<CustomPaint>(
        find.descendant(
          of: find.byType(Skeleton),
          matching: find.byType(CustomPaint),
        ),
      );
      final painter2 = cp2.painter!;
      final paint2 = debugShimmerPainterPaint(painter2)!;

      expect(identical(painter1, painter2), isTrue);
      expect(identical(paint1, paint2), isTrue);
      expect(
        find.descendant(
          of: find.byType(Skeleton),
          matching: find.byType(RepaintBoundary),
        ),
        findsOneWidget,
      );
      final bounds = debugShimmerGradientBounds(0.5, const Size(300, 16));
      expect(bounds.endX - bounds.beginX, closeTo(300, 0.001));
      expect(bounds.endX.abs(), lessThan(1000));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'GenerativeMediaCover reuses cached background Paint across paints',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 120,
              height: 120,
              child: GenerativeMediaCover(seed: 'cover-seed-1', isVideo: false),
            ),
          ),
        ),
      );

      final cp = tester.widget<CustomPaint>(
        find.descendant(
          of: find.byType(GenerativeMediaCover),
          matching: find.byType(CustomPaint),
        ),
      );
      final painter = cp.painter!;
      final paintBefore = debugGeneratedCoverPainterPaint(painter)!;

      for (var i = 0; i < 3; i++) {
        final recorder = ui.PictureRecorder();
        painter.paint(ui.Canvas(recorder), const Size(120, 120));
        recorder.endRecording();
      }

      final paintAfter = debugGeneratedCoverPainterPaint(painter)!;
      expect(identical(paintBefore, paintAfter), isTrue);
      expect(tester.takeException(), isNull);
    },
  );
}
