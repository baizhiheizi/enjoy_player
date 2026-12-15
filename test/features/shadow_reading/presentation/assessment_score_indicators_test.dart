import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/assessment_score_indicators.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/score_level.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

void main() {
  testWidgets(
    'OverallScoreRing uses determinate CircularProgressIndicator with level track',
    (tester) async {
      final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF));
      final theme = ThemeData.from(
        colorScheme: scheme,
      ).copyWith(extensions: [EnjoyThemeTokens.build(scheme)]);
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

      final indicator = tester.widget<CircularProgressIndicator>(
        find.byType(CircularProgressIndicator),
      );
      expect(indicator.value, closeTo(0.84, 1e-6));
      expect(
        indicator.backgroundColor,
        assessmentScoreBackground(tokens, AssessmentScoreLevel.good),
      );
      expect(
        indicator.color,
        assessmentScoreColor(tokens, AssessmentScoreLevel.good),
      );
    },
  );
}
