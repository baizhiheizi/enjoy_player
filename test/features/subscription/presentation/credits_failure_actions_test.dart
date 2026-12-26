import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/routing/route_paths.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/features/subscription/presentation/credits_failure_actions.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

void main() {
  final l10n = lookupAppLocalizations(const Locale('en'));

  Future<void> pumpHarness(
    WidgetTester tester, {
    required CreditsFailure failure,
  }) async {
    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () {
                  final localizations = AppLocalizations.of(context)!;
                  AppNotice.error(
                    context,
                    creditsFailureMessage(failure, localizations),
                    action: creditsCtaAction(
                      GoRouter.of(context),
                      localizations,
                    ),
                  );
                },
                child: const Text('trigger'),
              ),
            ),
          ),
        ),
        GoRoute(
          path: '/subscription',
          builder: (context, state) =>
              const Scaffold(body: Text('subscription-page')),
        ),
      ],
    );

    final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF));
    await tester.pumpWidget(
      MaterialApp.router(
        routerConfig: router,
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: ThemeData(
          colorScheme: scheme,
          extensions: [EnjoyThemeTokens.build(scheme)],
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'envelope-bearing failure shows numbered message and CTA navigates',
    (tester) async {
      await pumpHarness(
        tester,
        failure: CreditsFailure(
          'HTTP 402',
          requiredCredits: 750,
          usedCredits: 800,
          limitCredits: 1000,
          resetAt: DateTime.utc(2026, 8, 31),
        ),
      );

      await tester.tap(find.text('trigger'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(
        find.textContaining('750'),
        findsOneWidget,
        reason: 'message must spell out the required credits',
      );
      expect(find.textContaining('200'), findsOneWidget);
      expect(find.text('HTTP 402'), findsNothing);

      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.subscriptionViewPlansAndPackages));
      await tester.pumpAndSettle();

      expect(find.text('subscription-page'), findsOneWidget);
    },
  );

  testWidgets('envelope-less failure falls back to the generic copy', (
    tester,
  ) async {
    await pumpHarness(tester, failure: const CreditsFailure('HTTP 402'));

    await tester.tap(find.text('trigger'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(
      find.text(l10n.subscriptionCreditsLimitMessageWithPackages),
      findsOneWidget,
    );
    expect(find.text('HTTP 402'), findsNothing);

    expect(
      find.widgetWithText(TextButton, l10n.subscriptionViewPlansAndPackages),
      findsOneWidget,
    );
  });

  testWidgets('repeated credits failures replace rather than stack (FR-006)', (
    tester,
  ) async {
    await pumpHarness(tester, failure: const CreditsFailure('HTTP 402'));

    await tester.tap(find.text('trigger'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('trigger'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.text(l10n.subscriptionViewPlansAndPackages), findsOneWidget);
  });

  group('CreditsCtaButton', () {
    Future<void> pumpCta(
      WidgetTester tester, {
      CreditsCtaStyle style = CreditsCtaStyle.text,
    }) async {
      final router = GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) => Scaffold(
              body: Center(child: CreditsCtaButton(style: style)),
            ),
          ),
          GoRoute(
            path: kSubscriptionRoutePath,
            builder: (context, state) =>
                const Scaffold(body: Text('subscription-page')),
          ),
        ],
      );

      final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF));
      await tester.pumpWidget(
        MaterialApp.router(
          routerConfig: router,
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: ThemeData(
            colorScheme: scheme,
            extensions: [EnjoyThemeTokens.build(scheme)],
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('shows the unified label and navigates to the subscription', (
      tester,
    ) async {
      await pumpCta(tester);

      expect(find.text(l10n.subscriptionViewPlansAndPackages), findsOneWidget);

      await tester.tap(find.text(l10n.subscriptionViewPlansAndPackages));
      await tester.pumpAndSettle();

      expect(find.text('subscription-page'), findsOneWidget);
    });

    testWidgets('the brand style keeps the same label and destination', (
      tester,
    ) async {
      await pumpCta(tester, style: CreditsCtaStyle.brand);

      expect(find.text(l10n.subscriptionViewPlansAndPackages), findsOneWidget);

      await tester.tap(find.text(l10n.subscriptionViewPlansAndPackages));
      await tester.pumpAndSettle();

      expect(find.text('subscription-page'), findsOneWidget);
    });

    testWidgets('the ghost style keeps the same label and destination', (
      tester,
    ) async {
      await pumpCta(tester, style: CreditsCtaStyle.ghost);

      expect(find.text(l10n.subscriptionViewPlansAndPackages), findsOneWidget);

      await tester.tap(find.text(l10n.subscriptionViewPlansAndPackages));
      await tester.pumpAndSettle();

      expect(find.text('subscription-page'), findsOneWidget);
    });
  });

  testWidgets('creditsCtaAction carries the label and navigates', (
    tester,
  ) async {
    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => const Scaffold(body: Text('home-page')),
        ),
        GoRoute(
          path: kSubscriptionRoutePath,
          builder: (context, state) =>
              const Scaffold(body: Text('subscription-page')),
        ),
      ],
    );

    final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF));
    await tester.pumpWidget(
      MaterialApp.router(
        routerConfig: router,
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: ThemeData(
          colorScheme: scheme,
          extensions: [EnjoyThemeTokens.build(scheme)],
        ),
      ),
    );
    await tester.pumpAndSettle();

    final action = creditsCtaAction(router, l10n);
    expect(action.label, l10n.subscriptionViewPlansAndPackages);

    action.onPressed();
    await tester.pumpAndSettle();

    expect(find.text('subscription-page'), findsOneWidget);
  });

  group('purchaseErrorMessage', () {
    test('maps typed StateError pay-url sentinels to localized messages', () {
      expect(
        purchaseErrorMessage(
          StateError('missing_pay_url'),
          l10n,
          fallback: l10n.subscriptionPurchaseFailed,
        ),
        l10n.subscriptionPaymentUrlMissing,
      );
      expect(
        purchaseErrorMessage(
          StateError('invalid_pay_url'),
          l10n,
          fallback: l10n.subscriptionPurchaseFailed,
        ),
        l10n.subscriptionPaymentUrlMissing,
      );
      expect(
        purchaseErrorMessage(
          StateError('launch_failed'),
          l10n,
          fallback: l10n.subscriptionPurchaseFailed,
        ),
        l10n.subscriptionPaymentLaunchFailed,
      );
    });

    test(
      'does not misfire on unrelated exceptions whose toString contains sentinel text',
      () {
        expect(
          purchaseErrorMessage(
            Exception('unrelated error mentioning missing_pay_url'),
            l10n,
            fallback: l10n.creditsPackagePurchaseFailed,
          ),
          l10n.creditsPackagePurchaseFailed,
        );
        expect(
          purchaseErrorMessage(
            Exception('unrelated error mentioning launch_failed'),
            l10n,
            fallback: l10n.creditsPackagePurchaseFailed,
          ),
          l10n.creditsPackagePurchaseFailed,
        );
      },
    );

    test(
      'maps CreditsFailure, SubscriptionConflictFailure, and AppFailure',
      () {
        expect(
          purchaseErrorMessage(
            const CreditsFailure('HTTP 402'),
            l10n,
            fallback: l10n.subscriptionPurchaseFailed,
          ),
          l10n.subscriptionCreditsLimitMessageWithPackages,
        );
        expect(
          purchaseErrorMessage(
            const SubscriptionConflictFailure(''),
            l10n,
            fallback: l10n.subscriptionPurchaseFailed,
            conflictFallback: l10n.subscriptionAutoRenewConflict,
          ),
          l10n.subscriptionAutoRenewConflict,
        );
        expect(
          purchaseErrorMessage(
            const SubscriptionConflictFailure('stripe_active'),
            l10n,
            fallback: l10n.subscriptionPurchaseFailed,
            conflictFallback: l10n.subscriptionStoreConflictStripeActive,
          ),
          l10n.subscriptionStoreConflictStripeActive,
        );
        expect(
          purchaseErrorMessage(
            const SubscriptionConflictFailure('Server conflict detail'),
            l10n,
            fallback: l10n.subscriptionPurchaseFailed,
            conflictFallback: l10n.subscriptionAutoRenewConflict,
          ),
          'Server conflict detail',
        );
        expect(
          purchaseErrorMessage(
            const NetworkFailure('Custom network message'),
            l10n,
            fallback: l10n.subscriptionPurchaseFailed,
          ),
          'Custom network message',
        );
        expect(
          purchaseErrorMessage(
            const NetworkFailure(''),
            l10n,
            fallback: l10n.subscriptionPurchaseFailed,
          ),
          l10n.subscriptionPurchaseFailed,
        );
      },
    );
  });
}
