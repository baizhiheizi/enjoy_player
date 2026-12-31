import 'dart:async';

import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/skeleton.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/library/application/learning_statistics_provider.dart';
import 'package:enjoy_player/features/library/domain/learning_statistics.dart';
import 'package:enjoy_player/features/library/presentation/todays_goal_card.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _GoalAuthCtrl extends AuthCtrl {
  @override
  Future<AuthState> build() async => const AuthSignedIn(
    profile: UserProfile(id: 'u1', email: 'a@b.com', name: 'A', goal: 15),
  );
}

Widget _wrapGoal({
  required List<Override> overrides,
  Locale locale = const Locale('en'),
  double width = 320,
}) {
  final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF));
  return ProviderScope(
    overrides: [authCtrlProvider.overrideWith(_GoalAuthCtrl.new), ...overrides],
    child: MaterialApp(
      locale: locale,
      theme: ThemeData(
        colorScheme: scheme,
        extensions: [EnjoyThemeTokens.build(scheme)],
      ),
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Center(
          child: SizedBox(width: width, child: const TodaysGoalCard()),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('loading shimmer fits narrow 280px card without overflow', (
    tester,
  ) async {
    final completer = Completer<LearningStatistics?>();
    await tester.pumpWidget(
      _wrapGoal(
        width: 280,
        overrides: [
          learningStatisticsProvider.overrideWith((ref) => completer.future),
        ],
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));

    expect(tester.takeException(), isNull);
    expect(find.byType(SkeletonTickerHost), findsOneWidget);
    expect(find.byType(Skeleton), findsWidgets);
  });

  testWidgets('uses localized semantics in zh and allows 2 lines for summary', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrapGoal(
        locale: const Locale('zh'),
        width: 300,
        overrides: [
          learningStatisticsProvider.overrideWith(
            (ref) async => LearningStatistics(
              today: const PeriodStats(
                recordingDurationMs: 5 * 60 * 1000,
                recordingCount: 3,
              ),
              week: PeriodStats.zero(),
              month: PeriodStats.zero(),
            ),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    final l10n = await AppLocalizations.delegate.load(const Locale('zh'));
    final expectedSemantics = l10n.homeGoalSemantics(
      33,
      5,
      15,
      l10n.homeMinutes,
    );
    expect(
      find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.label == expectedSemantics,
      ),
      findsOneWidget,
    );

    final summaryText = tester.widget<Text>(
      find.text(l10n.homeGoalProgressRemaining(5, 15, 10)),
    );
    expect(summaryText.maxLines, 2);
  });

  testWidgets('error state renders EnjoyButton.ghost retry control', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrapGoal(
        overrides: [
          learningStatisticsProvider.overrideWith(
            (ref) async => throw StateError('offline'),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    final retryButton = tester.widget<EnjoyButton>(find.byType(EnjoyButton));
    expect(retryButton.variant, EnjoyButtonVariant.ghost);
    expect(retryButton.size, EnjoyButtonSize.small);
  });
}
