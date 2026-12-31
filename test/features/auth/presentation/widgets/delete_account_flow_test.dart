import 'dart:async';

import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/settings/presentation/widgets/sections/account_section.dart';
import 'package:enjoy_player/features/subscription/application/subscription_status_provider.dart';
import 'package:enjoy_player/features/subscription/domain/auto_renew_billing.dart';
import 'package:enjoy_player/features/subscription/domain/subscription_status.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../fakes/fakes.dart';

const _fakeProfile = UserProfile(
  id: 'user-1',
  email: 'reader@example.com',
  name: 'Reader',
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

Widget _harness({
  required FakeAuthCtrl authCtrl,
  SubscriptionStatus subscriptionStatus = _freeStatus,
}) {
  final scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF7B61FF),
    brightness: Brightness.dark,
  );
  final router = GoRouter(
    initialLocation: '/settings/account-security',
    routes: [
      GoRoute(
        path: '/settings/account-security',
        builder: (_, _) => const Scaffold(
          body: SingleChildScrollView(
            padding: EdgeInsets.all(24),
            child: AccountSection(),
          ),
        ),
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('AccountSection cancel leaves user signed in', (tester) async {
    final authCtrl = FakeAuthCtrl.signedIn(profile: _fakeProfile);
    await tester.pumpWidget(_harness(authCtrl: authCtrl));
    await tester.pumpAndSettle();

    final l10n = await AppLocalizations.delegate.load(const Locale('en', 'US'));
    await tester.tap(find.text(l10n.authDeleteAccount));
    await tester.pumpAndSettle();

    expect(find.text(l10n.authDeleteAccountConfirmTitle), findsOneWidget);
    expect(find.text(l10n.authDeleteAccountConfirmMessage), findsOneWidget);

    await tester.tap(find.text(l10n.authCancel));
    await tester.pumpAndSettle();

    expect(authCtrl.deleteCalls(), 0);
    expect(find.text('SIGN_IN_PAGE'), findsNothing);
    expect(find.byType(AccountSection), findsOneWidget);
  });

  testWidgets(
    'AccountSection confirm deletes account and navigates to /sign-in',
    (tester) async {
      final authCtrl = FakeAuthCtrl.signedIn(profile: _fakeProfile);
      await tester.pumpWidget(_harness(authCtrl: authCtrl));
      await tester.pumpAndSettle();

      final l10n = await AppLocalizations.delegate.load(
        const Locale('en', 'US'),
      );
      await tester.tap(find.text(l10n.authDeleteAccount));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.authDeleteAccountConfirmAction));
      await tester.pumpAndSettle();

      expect(authCtrl.deleteCalls(), 1);
      expect(find.text('SIGN_IN_PAGE'), findsOneWidget);
    },
  );

  testWidgets(
    'AccountSection shows error notice and stays signed in on failure',
    (tester) async {
      final authCtrl = FakeAuthCtrl.signedIn(
        profile: _fakeProfile,
        deleteError: const AuthFailure(
          'Too many requests',
          code: AuthFailureCode.rateLimited,
        ),
        signOutOnSessionRevoked: true,
      );
      await tester.pumpWidget(_harness(authCtrl: authCtrl));
      await tester.pumpAndSettle();

      final l10n = await AppLocalizations.delegate.load(
        const Locale('en', 'US'),
      );
      await tester.tap(find.text(l10n.authDeleteAccount));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.authDeleteAccountConfirmAction));
      await tester.pumpAndSettle();

      expect(authCtrl.deleteCalls(), 1);
      expect(find.text('SIGN_IN_PAGE'), findsNothing);
      expect(find.text(l10n.authDeleteAccountRateLimited), findsOneWidget);
    },
  );

  testWidgets(
    'AccountSection shows Apple subscription warning when active Apple sub exists',
    (tester) async {
      final authCtrl = FakeAuthCtrl.signedIn(profile: _fakeProfile);
      await tester.pumpWidget(
        _harness(authCtrl: authCtrl, subscriptionStatus: _activeAppleStatus),
      );
      await tester.pumpAndSettle();

      final l10n = await AppLocalizations.delegate.load(
        const Locale('en', 'US'),
      );
      await tester.tap(find.text(l10n.authDeleteAccount));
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
      final authCtrl = FakeAuthCtrl.signedIn(profile: _fakeProfile);
      await tester.pumpWidget(_harness(authCtrl: authCtrl));
      await tester.pumpAndSettle();

      final l10n = await AppLocalizations.delegate.load(
        const Locale('en', 'US'),
      );
      await tester.tap(find.text(l10n.authDeleteAccount));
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

  testWidgets('AccountSection disables delete row while request is active', (
    tester,
  ) async {
    final completer = Completer<void>();
    final authCtrl = FakeAuthCtrl.signedIn(
      profile: _fakeProfile,
      deleteCompleter: completer,
      signOutOnSessionRevoked: true,
    );
    await tester.pumpWidget(_harness(authCtrl: authCtrl));
    await tester.pumpAndSettle();

    final l10n = await AppLocalizations.delegate.load(const Locale('en', 'US'));
    await tester.tap(find.text(l10n.authDeleteAccount));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.authDeleteAccountConfirmAction));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    final pressable = tester.widget<EnjoyPressable>(
      find.ancestor(
        of: find.text(l10n.authDeleteAccount),
        matching: find.byType(EnjoyPressable),
      ),
    );
    expect(pressable.onTap, isNull);
    expect(find.byType(LoadingIcon), findsOneWidget);

    completer.complete();
    await tester.pumpAndSettle();

    expect(find.text('SIGN_IN_PAGE'), findsOneWidget);
  });

  testWidgets(
    'AccountSection redirects to /sign-in on 401 sessionRevoked failure',
    (tester) async {
      final authCtrl = FakeAuthCtrl.signedIn(
        profile: _fakeProfile,
        deleteError: const AuthFailure(
          'Unauthorized',
          code: AuthFailureCode.sessionRevoked,
        ),
        signOutOnSessionRevoked: true,
      );
      await tester.pumpWidget(_harness(authCtrl: authCtrl));
      await tester.pumpAndSettle();

      final l10n = await AppLocalizations.delegate.load(
        const Locale('en', 'US'),
      );
      await tester.tap(find.text(l10n.authDeleteAccount));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.authDeleteAccountConfirmAction));
      await tester.pumpAndSettle();

      expect(authCtrl.deleteCalls(), 1);
      expect(find.text(l10n.authDeleteAccountSessionExpired), findsOneWidget);
      expect(find.text('SIGN_IN_PAGE'), findsOneWidget);
    },
  );
}
