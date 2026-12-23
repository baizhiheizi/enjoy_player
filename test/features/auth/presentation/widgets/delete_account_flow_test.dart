import 'dart:async';

import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/application/profile_practice_stats_provider.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/auth/presentation/widgets/delete_account_flow.dart';
import 'package:enjoy_player/features/auth/presentation/widgets/profile_content.dart';
import 'package:enjoy_player/features/library/domain/learning_statistics.dart';
import 'package:enjoy_player/features/subscription/application/subscription_status_provider.dart';
import 'package:enjoy_player/features/subscription/domain/auto_renew_billing.dart';
import 'package:enjoy_player/features/subscription/domain/subscription_status.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_providers.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_stats.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

const _fakeProfile = UserProfile(
  id: 'user-1',
  email: 'reader@example.com',
  name: 'Reader',
);

const _emptyVocabStats = VocabularyStats(
  total: 0,
  due: 0,
  newCount: 0,
  learningCount: 0,
  reviewingCount: 0,
  masteredCount: 0,
);

const _freeStatus = SubscriptionStatus(
  subscriptionActive: false,
  subscriptionTier: SubscriptionTier.free,
);

const _activeAppleStatus = SubscriptionStatus(
  subscriptionActive: true,
  subscriptionTier: SubscriptionTier.pro,
  autoRenew: AutoRenewBilling(
    active: true,
    provider: 'apple',
    status: 'active',
    autoRenew: true,
    cancelAtPeriodEnd: false,
    tier: 'pro',
    interval: 'month',
  ),
);

class _FakeAuthCtrl extends AuthCtrl {
  _FakeAuthCtrl({this.deleteError, this.deleteCompleter});

  final Object? deleteError;
  final Completer<void>? deleteCompleter;
  int deleteCalls = 0;

  @override
  Future<AuthState> build() async => const AuthSignedIn(profile: _fakeProfile);

  @override
  Future<void> deleteAccount() async {
    deleteCalls++;
    if (deleteCompleter != null) {
      await deleteCompleter!.future;
    }
    if (deleteError != null) {
      if (deleteError case final AuthFailure failure
          when failure.code == AuthFailureCode.sessionRevoked) {
        state = const AsyncData(AuthSignedOut());
      }
      throw deleteError!;
    }
    state = const AsyncData(AuthSignedOut());
  }
}

class _FakePrefsCtrl extends AppPreferencesCtrl {
  @override
  Future<AppPreferencesState> build() async => AppPreferencesState.initial;
}

Widget _harness({
  required _FakeAuthCtrl authCtrl,
  SubscriptionStatus subscriptionStatus = _freeStatus,
}) {
  final scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF7B61FF),
    brightness: Brightness.dark,
  );
  final router = GoRouter(
    initialLocation: '/profile',
    routes: [
      GoRoute(
        path: '/profile',
        builder: (_, _) => const Scaffold(body: ProfileContent()),
      ),
      GoRoute(
        path: '/sign-in',
        builder: (_, _) => const Scaffold(body: Text('SIGN_IN_PAGE')),
      ),
    ],
  );
  return ProviderScope(
    overrides: [
      authCtrlProvider.overrideWith(() => authCtrl),
      appPreferencesCtrlProvider.overrideWith(_FakePrefsCtrl.new),
      profilePracticeStatsProvider.overrideWith(
        (ref) async => LearningStatistics.empty(),
      ),
      vocabularyStatsProvider.overrideWithValue(_emptyVocabStats),
      subscriptionStatusProvider.overrideWith(
        (ref) async => subscriptionStatus,
      ),
    ],
    child: MaterialApp.router(
      routerConfig: router,
      theme: ThemeData(
        colorScheme: scheme,
        useMaterial3: true,
        brightness: Brightness.dark,
        extensions: [EnjoyThemeTokens.build(scheme)],
      ),
      locale: const Locale('en', 'US'),
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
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

  testWidgets('ProfileContent cancel leaves user signed in', (tester) async {
    final authCtrl = _FakeAuthCtrl();
    await tester.pumpWidget(_harness(authCtrl: authCtrl));
    await tester.pumpAndSettle();

    final l10n = await AppLocalizations.delegate.load(const Locale('en', 'US'));
    final deleteFinder = find.text(l10n.authDeleteAccount);
    await _scrollUntilVisible(tester, deleteFinder);

    await tester.tap(deleteFinder);
    await tester.pumpAndSettle();

    expect(find.text(l10n.authDeleteAccountConfirmTitle), findsOneWidget);
    expect(find.text(l10n.authDeleteAccountConfirmMessage), findsOneWidget);

    await tester.tap(find.text(l10n.authCancel));
    await tester.pumpAndSettle();

    expect(authCtrl.deleteCalls, 0);
    expect(find.text('SIGN_IN_PAGE'), findsNothing);
    expect(find.byType(ProfileContent), findsOneWidget);
  });

  testWidgets(
    'ProfileContent confirm deletes account and navigates to /sign-in',
    (tester) async {
      final authCtrl = _FakeAuthCtrl();
      await tester.pumpWidget(_harness(authCtrl: authCtrl));
      await tester.pumpAndSettle();

      final l10n = await AppLocalizations.delegate.load(
        const Locale('en', 'US'),
      );
      final deleteFinder = find.text(l10n.authDeleteAccount);
      await _scrollUntilVisible(tester, deleteFinder);

      await tester.tap(deleteFinder);
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.authDeleteAccountConfirmAction));
      await tester.pumpAndSettle();

      expect(authCtrl.deleteCalls, 1);
      expect(find.text('SIGN_IN_PAGE'), findsOneWidget);
    },
  );

  testWidgets(
    'ProfileContent shows error notice and stays signed in on failure',
    (tester) async {
      final authCtrl = _FakeAuthCtrl(
        deleteError: const AuthFailure(
          'Too many requests',
          code: AuthFailureCode.rateLimited,
        ),
      );
      await tester.pumpWidget(_harness(authCtrl: authCtrl));
      await tester.pumpAndSettle();

      final l10n = await AppLocalizations.delegate.load(
        const Locale('en', 'US'),
      );
      final deleteFinder = find.text(l10n.authDeleteAccount);
      await _scrollUntilVisible(tester, deleteFinder);

      await tester.tap(deleteFinder);
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.authDeleteAccountConfirmAction));
      await tester.pumpAndSettle();

      expect(authCtrl.deleteCalls, 1);
      expect(find.text('SIGN_IN_PAGE'), findsNothing);
      expect(find.text(l10n.authDeleteAccountRateLimited), findsOneWidget);
    },
  );

  testWidgets(
    'ProfileContent shows Apple subscription warning when active Apple sub exists',
    (tester) async {
      final authCtrl = _FakeAuthCtrl();
      await tester.pumpWidget(
        _harness(authCtrl: authCtrl, subscriptionStatus: _activeAppleStatus),
      );
      await tester.pumpAndSettle();

      final l10n = await AppLocalizations.delegate.load(
        const Locale('en', 'US'),
      );
      final deleteFinder = find.text(l10n.authDeleteAccount);
      await _scrollUntilVisible(tester, deleteFinder);

      await tester.tap(deleteFinder);
      await tester.pumpAndSettle();

      expect(
        find.text(l10n.authDeleteAccountAppleSubscriptionNote),
        findsOneWidget,
      );
      expect(
        find.text(l10n.authDeleteAccountManageAppleSubscription),
        findsOneWidget,
      );
      expect(
        find.text(l10n.authDeleteAccountGooglePlaySubscriptionNote),
        findsNothing,
      );
    },
  );

  testWidgets('iOS store build shows Apple note even without active sub', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      final authCtrl = _FakeAuthCtrl();
      await tester.pumpWidget(_harness(authCtrl: authCtrl));
      await tester.pumpAndSettle();

      final l10n = await AppLocalizations.delegate.load(
        const Locale('en', 'US'),
      );
      final deleteFinder = find.text(l10n.authDeleteAccount);
      await _scrollUntilVisible(tester, deleteFinder);

      await tester.tap(deleteFinder);
      await tester.pumpAndSettle();

      expect(
        find.text(l10n.authDeleteAccountAppleSubscriptionNote),
        findsOneWidget,
      );
      expect(
        find.text(l10n.authDeleteAccountGooglePlaySubscriptionNote),
        findsNothing,
      );
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('ProfileContent disables delete button while request is active', (
    tester,
  ) async {
    final completer = Completer<void>();
    final authCtrl = _FakeAuthCtrl(deleteCompleter: completer);
    await tester.pumpWidget(_harness(authCtrl: authCtrl));
    await tester.pumpAndSettle();

    final l10n = await AppLocalizations.delegate.load(const Locale('en', 'US'));
    final deleteFinder = find.text(l10n.authDeleteAccount);
    await _scrollUntilVisible(tester, deleteFinder);

    await tester.tap(deleteFinder);
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.authDeleteAccountConfirmAction));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    final button = tester.widget<DeleteAccountButton>(
      find.byType(DeleteAccountButton),
    );
    expect(button.busy, isTrue);
    expect(button.onPressed, isNull);
    expect(find.byType(LoadingIcon), findsOneWidget);

    completer.complete();
    await tester.pumpAndSettle();

    expect(find.text('SIGN_IN_PAGE'), findsOneWidget);
  });

  testWidgets(
    'ProfileContent redirects to /sign-in on 401 sessionRevoked failure',
    (tester) async {
      final authCtrl = _FakeAuthCtrl(
        deleteError: const AuthFailure(
          'Unauthorized',
          code: AuthFailureCode.sessionRevoked,
        ),
      );
      await tester.pumpWidget(_harness(authCtrl: authCtrl));
      await tester.pumpAndSettle();

      final l10n = await AppLocalizations.delegate.load(
        const Locale('en', 'US'),
      );
      final deleteFinder = find.text(l10n.authDeleteAccount);
      await _scrollUntilVisible(tester, deleteFinder);

      await tester.tap(deleteFinder);
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.authDeleteAccountConfirmAction));
      await tester.pumpAndSettle();

      expect(authCtrl.deleteCalls, 1);
      expect(find.text(l10n.authDeleteAccountSessionExpired), findsOneWidget);
      expect(find.text('SIGN_IN_PAGE'), findsOneWidget);
    },
  );
}
