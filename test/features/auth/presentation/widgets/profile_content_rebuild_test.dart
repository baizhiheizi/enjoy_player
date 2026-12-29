import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/application/profile_practice_stats_provider.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/auth/presentation/widgets/profile_content.dart';
import 'package:enjoy_player/features/credits/application/credits_summary_provider.dart';
import 'package:enjoy_player/features/credits/domain/credits_summary.dart';
import 'package:enjoy_player/features/library/domain/learning_statistics.dart';
import 'package:enjoy_player/features/update/application/update_controller.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_providers.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_stats.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _SignedInAuthCtrl extends AuthCtrl {
  @override
  Future<AuthState> build() async => const AuthSignedIn(
    profile: UserProfile(
      id: 'user-1',
      email: 'reader@example.com',
      name: 'Reader',
      balance: 10.0,
    ),
  );
}

class _FakePrefsCtrl extends AppPreferencesCtrl {
  @override
  Future<AppPreferencesState> build() async => AppPreferencesState.initial;
}

class _VocabStatsNotifier extends Notifier<VocabularyStats> {
  @override
  VocabularyStats build() => const VocabularyStats(
    total: 5,
    due: 2,
    newCount: 1,
    learningCount: 2,
    reviewingCount: 1,
    masteredCount: 1,
  );

  void setDue(int due) {
    state = VocabularyStats(
      total: state.total,
      due: due,
      newCount: state.newCount,
      learningCount: state.learningCount,
      reviewingCount: state.reviewingCount,
      masteredCount: state.masteredCount,
    );
  }
}

class _BadgeNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void setAvailable(bool v) => state = v;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'leaf consumers isolate rebuilds when vocabularyStatsProvider or update badge changes',
    (tester) async {
      final vocabNotifierProvider =
          NotifierProvider<_VocabStatsNotifier, VocabularyStats>(
            _VocabStatsNotifier.new,
          );
      final badgeProvider = NotifierProvider<_BadgeNotifier, bool>(
        _BadgeNotifier.new,
      );

      var creditsSummaryReads = 0;
      var practiceStatsReads = 0;

      final container = ProviderContainer(
        overrides: [
          authCtrlProvider.overrideWith(_SignedInAuthCtrl.new),
          appPreferencesCtrlProvider.overrideWith(_FakePrefsCtrl.new),
          vocabularyStatsProvider.overrideWith(
            (ref) => ref.watch(vocabNotifierProvider),
          ),
          updateAvailableBadgeProvider.overrideWith(
            (ref) => ref.watch(badgeProvider),
          ),
          creditsSummaryProvider.overrideWith((ref) async {
            creditsSummaryReads++;
            return const CreditsSummary(
              tier: 'free',
              dailyUsed: 0,
              dailyLimit: 1000,
              dailyRemaining: 1000,
              permanentAvailable: 0,
              resetAt: 0,
            );
          }),
          profilePracticeStatsProvider.overrideWith((ref) async {
            practiceStatsReads++;
            return LearningStatistics.empty();
          }),
        ],
      );
      addTearDown(container.dispose);

      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final scheme = ColorScheme.fromSeed(
        seedColor: const Color(0xFF7B61FF),
        brightness: Brightness.dark,
      );
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: ThemeData(
              colorScheme: scheme,
              useMaterial3: true,
              brightness: Brightness.dark,
              extensions: [EnjoyThemeTokens.build(scheme)],
            ),
            locale: const Locale('en', 'US'),
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const Scaffold(body: ProfileContent()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(creditsSummaryReads, 1);
      expect(practiceStatsReads, 1);
      expect(find.text('2 due'), findsOneWidget);

      container.read(vocabNotifierProvider.notifier).setDue(7);
      container.read(badgeProvider.notifier).setAvailable(true);
      await tester.pump();

      expect(find.text('7 due'), findsOneWidget);
      expect(creditsSummaryReads, 1);
      expect(practiceStatsReads, 1);
    },
  );
}
