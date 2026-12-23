import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/credits/application/todays_credits_provider.dart';
import 'package:enjoy_player/features/settings/presentation/widgets/sections/account_section.dart';
import 'package:enjoy_player/features/subscription/application/subscription_status_provider.dart';
import 'package:enjoy_player/features/subscription/domain/auto_renew_billing.dart';
import 'package:enjoy_player/features/subscription/domain/subscription_status.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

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

class _FakeAuthCtrl extends AuthCtrl {
  _FakeAuthCtrl({this.deleteError});

  final Object? deleteError;
  int deleteCalls = 0;

  @override
  Future<AuthState> build() async => const AuthSignedIn(profile: _fakeProfile);

  @override
  Future<void> deleteAccount() async {
    deleteCalls++;
    if (deleteError != null) {
      throw deleteError!;
    }
    state = const AsyncData(AuthSignedOut());
  }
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
    initialLocation: '/settings',
    routes: [
      GoRoute(
        path: '/settings',
        builder: (_, _) => const Scaffold(
          body: Padding(padding: EdgeInsets.all(24), child: AccountSection()),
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
      todaysCreditsUsedProvider.overrideWith((ref) => 100),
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

  testWidgets(
    'AccountSection shows Delete account and cancel preserves session',
    (tester) async {
      final authCtrl = _FakeAuthCtrl();
      await tester.pumpWidget(_harness(authCtrl: authCtrl));
      await tester.pumpAndSettle();

      final l10n = await AppLocalizations.delegate.load(
        const Locale('en', 'US'),
      );
      expect(find.text(l10n.authDeleteAccount), findsOneWidget);

      await tester.tap(find.text(l10n.authDeleteAccount));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.authCancel));
      await tester.pumpAndSettle();

      expect(authCtrl.deleteCalls, 0);
      expect(find.text('SIGN_IN_PAGE'), findsNothing);
      expect(find.byType(AccountSection), findsOneWidget);
    },
  );

  testWidgets(
    'AccountSection confirm deletes account and navigates to /sign-in',
    (tester) async {
      final authCtrl = _FakeAuthCtrl();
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

      await tester.tap(find.text(l10n.authDeleteAccountConfirmAction));
      await tester.pumpAndSettle();

      expect(authCtrl.deleteCalls, 1);
      expect(find.text('SIGN_IN_PAGE'), findsOneWidget);
    },
  );

  testWidgets('AccountSection keeps user signed in on deletion failure', (
    tester,
  ) async {
    final authCtrl = _FakeAuthCtrl(
      deleteError: const AuthFailure('boom', code: AuthFailureCode.serverError),
    );
    await tester.pumpWidget(_harness(authCtrl: authCtrl));
    await tester.pumpAndSettle();

    final l10n = await AppLocalizations.delegate.load(const Locale('en', 'US'));
    await tester.tap(find.text(l10n.authDeleteAccount));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.authDeleteAccountConfirmAction));
    await tester.pumpAndSettle();

    expect(authCtrl.deleteCalls, 1);
    expect(find.text('SIGN_IN_PAGE'), findsNothing);
    expect(find.text(l10n.authDeleteAccountFailed), findsOneWidget);
  });
}
