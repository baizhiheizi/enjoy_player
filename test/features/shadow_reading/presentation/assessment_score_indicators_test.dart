import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_progress_ring.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/assessment_score_indicators.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/score_level.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'OverallScoreRing uses EnjoyProgressRingPainter with level track and color',
    (tester) async {
      final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF));
      final theme = ThemeData.from(colorScheme: scheme)
          .copyWith(extensions: [EnjoyThemeTokens.build(scheme)]);
      final tokens = EnjoyThemeTokens.build(scheme);

      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: OverallScoreRing(
              score: 84,
              label: 'Overall',
              scheme: scheme,
              tt: theme.textTheme,
            ),
          ),
        ),
      );

      expect(find.byType(CircularProgressIndicator), findsNothing);
      final paint = tester.widget<CustomPaint>(
        find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is EnjoyProgressRingPainter,
        ),
      );
      final painter = paint.painter! as EnjoyProgressRingPainter;
      expect(painter.progress, closeTo(0.84, 1e-6));
      expect(
        painter.trackColor,
        assessmentScoreBackground(tokens, AssessmentScoreLevel.good),
      );
      expect(
        painter.progressColor,
        assessmentScoreColor(tokens, AssessmentScoreLevel.good),
      );
    },
  );
}
