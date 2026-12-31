import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/transcript/transcript_density.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('TranscriptDensity', () {
    final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF1144AA));
    final tok = EnjoyThemeTokens.build(scheme);

    Future<TranscriptDensity> readDensityForWidth(
      WidgetTester tester,
      double width,
    ) async {
      tester.view.physicalSize = Size(width, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      late TranscriptDensity density;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(colorScheme: scheme, extensions: [tok]),
          home: Builder(
            builder: (context) {
              density = transcriptDensityOf(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      return density;
    }

    testWidgets('compact viewport returns phone-aligned values', (
      tester,
    ) async {
      final density = await readDensityForWidth(tester, 390);
      expect(density.listHorizontalPadding, tok.space16);
      expect(density.listVerticalPadding, tok.space4);
      expect(density.lineInterGap, 2);
      expect(density.echoBottomPanelGap, tok.space4);
    });

    testWidgets('wide viewport returns full desktop values', (tester) async {
      final density = await readDensityForWidth(tester, 1024);
      expect(density.listHorizontalPadding, tok.space12);
      expect(density.listVerticalPadding, tok.space8);
      expect(density.lineInterGap, tok.space4);
      expect(density.echoBottomPanelGap, tok.space8);
    });

    test('equality is value-based', () {
      TranscriptDensity build() => (
        listHorizontalPadding: 16,
        listVerticalPadding: 4,
        lineInterGap: 2,
        echoBottomPanelGap: 4,
      );
      final a = build();
      final b = build();
      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
    });
  });
}
