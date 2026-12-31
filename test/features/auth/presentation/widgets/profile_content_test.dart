import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/credits/application/todays_credits_provider.dart';
import 'package:enjoy_player/features/library/domain/learning_statistics.dart';
import 'package:enjoy_player/features/subscription/application/current_tier_provider.dart';
import 'package:enjoy_player/features/subscription/application/subscription_status_provider.dart';
import 'package:enjoy_player/features/subscription/domain/subscription_status.dart';
import 'package:enjoy_player/features/update/application/update_controller.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_providers.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_stats.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:enjoy_player/shell/profile/profile_content.dart';
import 'package:enjoy_player/shell/profile/profile_practice_stats_provider.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../fakes/fakes.dart';

const _fakeProfile = UserProfile(
  id: 'user-1',
  email: 'reader@example.com',
  name: 'Reader',
  balance: 12.5,
  goal: 30,
);

const _emptyVocabStats = VocabularyStats(
  total: 0,
  due: 0,
  newCount: 0,
  learningCount: 0,
  reviewingCount: 0,
  masteredCount: 0,
);

Widget _harness(
  Widget child, {
  required FakeAuthCtrl authCtrl,
  VocabularyStats vocabStats = _emptyVocabStats,
  bool hasUpdate = false,
  List<Override> extraOverrides = const [],
}) {
  final scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF7B61FF),
    brightness: Brightness.dark,
  );
  return ProviderScope(
    overrides: [
      authCtrlProvider.overrideWith(() => authCtrl),
      appPreferencesCtrlProvider.overrideWith(FakeAppPreferencesCtrl.new),
      profilePracticeStatsProvider.overrideWith(
        (ref) async => LearningStatistics.empty(),
      ),
      vocabularyStatsProvider.overrideWithValue(vocabStats),
      updateAvailableBadgeProvider.overrideWith((ref) => hasUpdate),
      ...extraOverrides,
    ],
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
      home: Scaffold(body: child),
    ),
  );
}

Future<void> _scrollUntilVisible(WidgetTester tester, Finder finder) async {
  final scrollable = find.byType(Scrollable).first;
  for (var i = 0; i < 20 && finder.evaluate().isEmpty; i++) {
    await tester.drag(scrollable, const Offset(0, -300));
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'ProfileContent shows two clean nav groups without Preferences, Settings row, sign out, or delete account',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final authCtrl = FakeAuthCtrl.signedIn(profile: _fakeProfile);
      await tester.pumpWidget(
        _harness(const ProfileContent(), authCtrl: authCtrl),
      );
      await tester.pumpAndSettle();

      final l10n = await AppLocalizations.delegate.load(
        const Locale('en', 'US'),
      );

      expect(find.byType(RefreshIndicator), findsOneWidget);
      expect(find.byType(ListView), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('profile-settings-gear-button')),
        findsOneWidget,
      );
      expect(find.byIcon(EnjoyIcons.settings), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('profile-daily-goal-trigger')),
        findsOneWidget,
      );
      expect(find.text(l10n.profileDailyGoalBadge(30)), findsOneWidget);

      await _scrollUntilVisible(
        tester,
        find.text(l10n.profileCreditsUsageTile),
      );
      expect(
        find.text(l10n.profileGroupLearningAssets.toUpperCase()),
        findsOneWidget,
      );
      expect(
        find.text(l10n.profileGroupMembershipBilling.toUpperCase()),
        findsOneWidget,
      );
      expect(find.text(l10n.profileSectionPreferences), findsNothing);
      expect(find.text(l10n.settingsTitle), findsNothing);
      expect(find.text(l10n.authSignOut), findsNothing);
      expect(find.text(l10n.authDeleteAccount), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('ProfileContent hides mobile header gear on desktop widths', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final authCtrl = FakeAuthCtrl.signedIn(profile: _fakeProfile);
    await tester.pumpWidget(
      _harness(const ProfileContent(), authCtrl: authCtrl),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey<String>('profile-settings-gear-button')),
      findsNothing,
    );
  });

  testWidgets('ProfileContent renders update dot on mobile gear button', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    try {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final authCtrl = FakeAuthCtrl.signedIn(profile: _fakeProfile);
      await tester.pumpWidget(
        _harness(const ProfileContent(), authCtrl: authCtrl, hasUpdate: true),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey<String>('profile-settings-update-dot')),
        findsOneWidget,
      );
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets(
    'ProfileContent shows plain due-review count on Vocabulary when due > 0',
    (tester) async {
      final authCtrl = FakeAuthCtrl.signedIn(profile: _fakeProfile);
      await tester.pumpWidget(
        _harness(
          const ProfileContent(),
          authCtrl: authCtrl,
          vocabStats: const VocabularyStats(
            total: 5,
            due: 3,
            newCount: 1,
            learningCount: 2,
            reviewingCount: 1,
            masteredCount: 1,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final l10n = await AppLocalizations.delegate.load(
        const Locale('en', 'US'),
      );

      await _scrollUntilVisible(tester, find.text(l10n.vocabularyProfileEntry));
      expect(find.text(l10n.vocabularyProfileEntry), findsOneWidget);
      expect(find.text(l10n.vocabularyReviewDueValue(3)), findsOneWidget);
    },
  );

  testWidgets('ProfileContent hides the due value when due is 0', (
    tester,
  ) async {
    final authCtrl = FakeAuthCtrl.signedIn(profile: _fakeProfile);
    await tester.pumpWidget(
      _harness(
        const ProfileContent(),
        authCtrl: authCtrl,
        vocabStats: const VocabularyStats(
          total: 5,
          due: 0,
          newCount: 1,
          learningCount: 2,
          reviewingCount: 1,
          masteredCount: 1,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final l10n = await AppLocalizations.delegate.load(const Locale('en', 'US'));

    await _scrollUntilVisible(tester, find.text(l10n.vocabularyProfileEntry));
    expect(find.text(l10n.vocabularyProfileEntry), findsOneWidget);
    expect(find.text(l10n.vocabularyReviewDueValue(0)), findsNothing);
  });

  testWidgets(
    'free tier at 95% daily credits surfaces running-low caption without duplicate upgrade CTA',
    (tester) async {
      final authCtrl = FakeAuthCtrl.signedIn(profile: _fakeProfile);
      await tester.pumpWidget(
        _harness(
          const ProfileContent(),
          authCtrl: authCtrl,
          extraOverrides: [
            currentTierProvider.overrideWithValue(SubscriptionTier.free),
            todaysCreditsUsedProvider.overrideWith((ref) => 950),
            subscriptionStatusProvider.overrideWith(
              (ref) async => const SubscriptionStatus(
                subscriptionActive: false,
                subscriptionTier: SubscriptionTier.free,
              ),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      final l10n = await AppLocalizations.delegate.load(
        const Locale('en', 'US'),
      );

      expect(find.text(l10n.profileCreditsRunningLow), findsOneWidget);
      expect(find.text(l10n.subscriptionUpgradeShort), findsNothing);
      expect(find.text(l10n.profileEditEntry), findsOneWidget);
    },
  );

  testWidgets(
    'pro tier at the same usage gets neither the caption nor the CTA',
    (tester) async {
      final authCtrl = FakeAuthCtrl.signedIn(profile: _fakeProfile);
      await tester.pumpWidget(
        _harness(
          const ProfileContent(),
          authCtrl: authCtrl,
          extraOverrides: [
            currentTierProvider.overrideWithValue(SubscriptionTier.pro),
            todaysCreditsUsedProvider.overrideWith((ref) => 57000),
            subscriptionStatusProvider.overrideWith(
              (ref) async => const SubscriptionStatus(
                subscriptionActive: true,
                subscriptionTier: SubscriptionTier.pro,
              ),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      final l10n = await AppLocalizations.delegate.load(
        const Locale('en', 'US'),
      );

      expect(find.text(l10n.profileCreditsRunningLow), findsOneWidget);
      expect(find.text(l10n.subscriptionUpgradeShort), findsNothing);
    },
  );
}
