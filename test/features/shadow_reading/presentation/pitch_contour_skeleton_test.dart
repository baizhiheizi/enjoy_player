import 'package:enjoy_player/core/theme/app_theme.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/skeleton.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/pitch_contour_skeleton.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Widget wrap(Widget child) => MaterialApp(
    theme: buildAppTheme(Brightness.light),
    home: Scaffold(body: child),
  );

  testWidgets('the skeleton paints with t.shape inside SkeletonTickerHost', (
    tester,
  ) async {
    await tester.pumpWidget(wrap(const PitchContourChartSkeleton(height: 64)));
    await tester.pump();

    expect(find.byType(SkeletonTickerHost), findsOneWidget);
    final paint = tester.widget<CustomPaint>(
      find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is PitchContourSkeletonPainter,
      ),
    );
    final painter = paint.painter! as PitchContourSkeletonPainter;
    final tokens = EnjoyThemeTokens.of(
      tester.element(find.byType(PitchContourChartSkeleton)),
    );
    expect(painter.baseColor, tokens.shape);
    expect(tester.getSize(find.byWidget(paint)).height, 64);
  });

  test('the painter repaints only when the base color changes', () {
    final black = PitchContourSkeletonPainter(baseColor: Colors.black);
    final alsoBlack = PitchContourSkeletonPainter(baseColor: Colors.black);
    final white = PitchContourSkeletonPainter(baseColor: Colors.white);

    expect(black.shouldRepaint(alsoBlack), isFalse);
    expect(black.shouldRepaint(white), isTrue);
  });
}
