import 'dart:async';

import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/error_state.dart';
import 'package:enjoy_player/data/api/api_client.dart';
import 'package:enjoy_player/data/api/services/subscription_api.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/credits/application/credits_packages_provider.dart';
import 'package:enjoy_player/features/credits/application/credits_summary_provider.dart';
import 'package:enjoy_player/features/credits/domain/credits_package.dart';
import 'package:enjoy_player/features/credits/domain/credits_summary.dart';
import 'package:enjoy_player/features/subscription/application/credits_refresh_hooks.dart';
import 'package:enjoy_player/features/subscription/application/store_iap_controller.dart';
import 'package:enjoy_player/features/subscription/application/subscription_plans_provider.dart';
import 'package:enjoy_player/features/subscription/application/subscription_status_provider.dart';
import 'package:enjoy_player/features/subscription/data/subscription_repository.dart';
import 'package:enjoy_player/features/subscription/domain/auto_renew_billing.dart';
import 'package:enjoy_player/features/subscription/domain/subscription_plan.dart';
import 'package:enjoy_player/features/subscription/domain/subscription_status.dart';
import 'package:enjoy_player/features/subscription/presentation/subscription_screen.dart';
import 'package:enjoy_player/features/subscription/presentation/widgets/subscription_status_card.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

import '../../../helpers/fake_url_launcher_platform.dart';

class _SignedInAuthCtrl extends AuthCtrl {
  @override
  Future<AuthState> build() async => const AuthSignedIn(
    profile: UserProfile(id: 'u1', email: 'a@b.com', name: 'Test'),
  );
}

const _emptySummary = CreditsSummary(
  tier: 'pro',
  dailyUsed: 0,
  dailyLimit: 60000,
  dailyRemaining: 60000,
  permanentAvailable: 0,
  resetAt: 0,
);

const _testPlans = [
  SubscriptionPlan(
    id: 'plan_monthly',
    tier: 'pro',
    interval: 'month',
    amount: 9.99,
  ),
  SubscriptionPlan(
    id: 'plan_yearly',
    tier: 'pro',
    interval: 'year',
    amount: 79.99,
  ),
];

Widget _harness(
  Widget child, {
  List<Override> overrides = const [],
  List<SubscriptionPlan> plans = _testPlans,
  AuthCtrl Function()? authCtrlFactory,
  Locale? locale,
}) {
  final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF));
  return ProviderScope(
    overrides: [
      authCtrlProvider.overrideWith(authCtrlFactory ?? _SignedInAuthCtrl.new),
      creditsWalletHookProvider.overrideWith(
        (ref) => (
          invalidateSummary: () => ref.invalidate(creditsSummaryProvider),
          fetchPermanentAvailable: () async =>
              (await ref.read(creditsSummaryProvider.future))
                  .permanentAvailable,
          invalidatePackages: () => ref.invalidate(creditsPackagesProvider),
        ),
      ),
      creditsPackagesProvider.overrideWith(
        (ref) async => const <CreditsPackage>[],
      ),
      creditsSummaryProvider.overrideWith((ref) async => _emptySummary),
      subscriptionPlansProvider.overrideWith((ref) async => plans),
      ...overrides,
    ],
    child: MaterialApp(
      locale: locale,
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: ThemeData(
        colorScheme: scheme,
        extensions: [EnjoyThemeTokens.build(scheme)],
      ),
      home: child,
    ),
  );
}

void _testDesktop(
  String description,
  Future<void> Function(WidgetTester) body,
) {
  testWidgets(description, (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    try {
      await body(tester);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    Intl.defaultLocale = 'en_US';
  });

  _testDesktop('shows loading skeleton while status loads', (tester) async {
    final completer = Completer<SubscriptionStatus>();
    addTearDown(() {
      if (!completer.isCompleted) {
        completer.complete(
          const SubscriptionStatus(
            subscriptionActive: true,
            subscriptionTier: SubscriptionTier.free,
          ),
        );
      }
    });

    await tester.pumpWidget(
      _harness(
        const SubscriptionScreen(),
        overrides: [
          subscriptionStatusProvider.overrideWith((ref) => completer.future),
        ],
      ),
    );
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byType(ListView), findsOneWidget);
  });

  _testDesktop('shows unified tier catalog for free users', (tester) async {
    await tester.pumpWidget(
      _harness(
        const SubscriptionScreen(),
        overrides: [
          subscriptionStatusProvider.overrideWith(
            (ref) async => const SubscriptionStatus(
              subscriptionActive: true,
              subscriptionTier: SubscriptionTier.free,
            ),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    final l10n = lookupAppLocalizations(const Locale('en'));
    expect(find.text(l10n.subscriptionTitle), findsWidgets);
    expect(find.text(l10n.subscriptionChoosePlan), findsOneWidget);
    expect(find.text(l10n.subscriptionTierFreeName), findsWidgets);
    expect(find.text(l10n.subscriptionTierLiteName), findsWidgets);
    expect(find.text(l10n.subscriptionTierProName), findsWidgets);
    expect(find.text(l10n.subscriptionTierCatalogChoosePro), findsOneWidget);
    expect(find.text(l10n.subscriptionTierCatalogChooseLite), findsOneWidget);
  });

  _testDesktop('shows retry on error', (tester) async {
    await tester.pumpWidget(
      _harness(
        const SubscriptionScreen(),
        overrides: [
          subscriptionStatusProvider.overrideWith(
            (ref) async => throw Exception('network'),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    final l10n = lookupAppLocalizations(const Locale('en'));
    expect(find.byType(ErrorState), findsOneWidget);
    expect(find.textContaining(l10n.subscriptionErrorLoading), findsOneWidget);
    expect(find.text(l10n.retry), findsOneWidget);
  });

  _testDesktop(
    'renders subscription screen on narrow phone without layout errors',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _harness(
          const SubscriptionScreen(),
          overrides: [
            subscriptionStatusProvider.overrideWith(
              (ref) async => const SubscriptionStatus(
                subscriptionActive: true,
                subscriptionTier: SubscriptionTier.free,
              ),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  _testDesktop(
    'auto-renew Pro hides tier catalog and shows membership cancel link',
    (tester) async {
      await tester.pumpWidget(
        _harness(
          const SubscriptionScreen(),
          overrides: [
            subscriptionStatusProvider.overrideWith(
              (ref) async => const SubscriptionStatus(
                subscriptionActive: true,
                subscriptionTier: SubscriptionTier.pro,
                autoRenew: AutoRenewBilling(
                  active: true,
                  provider: 'stripe',
                  status: 'active',
                  autoRenew: true,
                  cancelAtPeriodEnd: false,
                  interval: 'month',
                  amount: 9.99,
                  tier: 'pro',
                  currentPeriodEnd: '2026-08-01T00:00:00.000Z',
                ),
              ),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      final l10n = lookupAppLocalizations(const Locale('en'));
      expect(find.text(l10n.subscriptionProMemberTitle), findsOneWidget);
      expect(find.text(l10n.subscriptionAutoRenewCancel), findsOneWidget);
      expect(find.text(l10n.subscriptionTierCatalogChoosePro), findsNothing);
    },
  );

  _testDesktop(
    'free user with legacy balance shows the discoverable balance-to-credits card',
    (tester) async {
      await tester.pumpWidget(
        _harness(
          const SubscriptionScreen(),
          authCtrlFactory: () => _BalanceAuthCtrl(
            const UserProfile(
              id: 'u2',
              email: 'b@c.com',
              name: 'Balance',
              balance: 12.5,
            ),
          ),
          overrides: [
            subscriptionStatusProvider.overrideWith(
              (ref) async => const SubscriptionStatus(
                subscriptionActive: true,
                subscriptionTier: SubscriptionTier.free,
              ),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      final l10n = lookupAppLocalizations(const Locale('en'));
      await tester.scrollUntilVisible(
        find.text(l10n.subscriptionBalanceToCreditsTitle),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text(l10n.subscriptionBalanceToCreditsTitle), findsOneWidget);
      expect(find.text(l10n.subscriptionBalanceToCreditsCta), findsOneWidget);
    },
  );

  _testDesktop(
    'status card formats the expiration date and credits per app locale',
    (tester) async {
      const iso = '2026-08-01T00:00:00.000Z';
      final parsed = DateTime.parse(iso).toLocal();
      final enL10n = lookupAppLocalizations(const Locale('en'));
      final zhL10n = lookupAppLocalizations(const Locale('zh'));

      Future<void> pumpLocale(Locale locale) async {
        await tester.pumpWidget(
          _harness(
            const SubscriptionScreen(),
            locale: locale,
            overrides: [
              subscriptionStatusProvider.overrideWith(
                (ref) async => const SubscriptionStatus(
                  subscriptionActive: true,
                  subscriptionTier: SubscriptionTier.pro,
                  autoRenew: AutoRenewBilling(
                    active: true,
                    provider: 'stripe',
                    status: 'active',
                    autoRenew: true,
                    cancelAtPeriodEnd: false,
                    interval: 'month',
                    amount: 9.99,
                    tier: 'pro',
                    currentPeriodEnd: iso,
                  ),
                ),
              ),
            ],
          ),
        );
        await tester.pumpAndSettle();
      }

      await pumpLocale(const Locale('en'));
      expect(find.text(DateFormat.yMMMMd('en').format(parsed)), findsOneWidget);
      expect(
        find.text(enL10n.subscriptionDailyCredits('60,000')),
        findsOneWidget,
      );

      await pumpLocale(const Locale('zh'));
      expect(find.text(DateFormat.yMMMMd('zh').format(parsed)), findsOneWidget);
      expect(
        find.text(zhL10n.subscriptionDailyCredits('60,000')),
        findsOneWidget,
      );
    },
  );

  _testDesktop(
    'expired lite status renders free plan with never-expires and selectable Lite/Pro',
    (tester) async {
      const expiredIso = '2026-11-11T00:00:00.000Z';
      final formattedExpired = DateFormat.yMMMMd('en')
          .format(DateTime.parse(expiredIso).toLocal());

      await tester.pumpWidget(
        _harness(
          const SubscriptionScreen(),
          overrides: [
            subscriptionStatusProvider.overrideWith(
              (ref) async => const SubscriptionStatus(
                subscriptionActive: false,
                subscriptionTier: SubscriptionTier.lite,
                subscriptionExpireDate: expiredIso,
              ),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      final l10n = lookupAppLocalizations(const Locale('en'));
      expect(
        find.descendant(
          of: find.byType(SubscriptionStatusCard),
          matching: find.text(l10n.profileSubscriptionFree),
        ),
        findsOneWidget,
      );
      expect(find.text(l10n.subscriptionNeverExpires), findsOneWidget);
      expect(find.text(formattedExpired), findsNothing);
      expect(find.text(l10n.subscriptionDailyCredits('1,000')), findsOneWidget);
      expect(find.text(l10n.subscriptionTierCatalogChooseLite), findsOneWidget);
      expect(find.text(l10n.subscriptionTierCatalogChoosePro), findsOneWidget);
      expect(find.text(l10n.subscriptionTierCatalogExtendLite), findsNothing);
    },
  );

  _testDesktop(
    'expired pro status allows selecting Lite without downgrade block',
    (tester) async {
      await tester.pumpWidget(
        _harness(
          const SubscriptionScreen(),
          overrides: [
            subscriptionStatusProvider.overrideWith(
              (ref) async => const SubscriptionStatus(
                subscriptionActive: false,
                subscriptionTier: SubscriptionTier.pro,
                subscriptionExpireDate: '2026-11-11T00:00:00.000Z',
              ),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      final l10n = lookupAppLocalizations(const Locale('en'));
      expect(find.text(l10n.subscriptionTierCatalogChooseLite), findsOneWidget);
      expect(find.text(l10n.subscriptionTierCatalogNotSelected), findsNothing);
    },
  );

  _testDesktop(
    'tier catalog defaults to yearly, highlights Pro Recommended, and renders SGD + Lite 20k',
    (tester) async {
      const sgdPlans = [
        SubscriptionPlan(
          id: 'lite_month_sgd',
          tier: 'lite',
          interval: 'month',
          amount: 3.99,
          currency: 'SGD',
        ),
        SubscriptionPlan(
          id: 'lite_year_sgd',
          tier: 'lite',
          interval: 'year',
          amount: 24.99,
          currency: 'SGD',
        ),
        SubscriptionPlan(
          id: 'pro_month_sgd',
          tier: 'pro',
          interval: 'month',
          amount: 12.99,
          currency: 'SGD',
        ),
        SubscriptionPlan(
          id: 'pro_year_sgd',
          tier: 'pro',
          interval: 'year',
          amount: 126.99,
          currency: 'SGD',
        ),
      ];

      await tester.pumpWidget(
        _harness(
          const SubscriptionScreen(),
          plans: sgdPlans,
          overrides: [
            subscriptionStatusProvider.overrideWith(
              (ref) async => const SubscriptionStatus(
                subscriptionActive: true,
                subscriptionTier: SubscriptionTier.free,
              ),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      final l10n = lookupAppLocalizations(const Locale('en'));
      expect(find.text(r'S$126.99'), findsOneWidget);
      expect(find.text(r'S$24.99'), findsOneWidget);
      expect(
        find.text(l10n.subscriptionTierCatalogRecommended),
        findsOneWidget,
      );
      expect(
        find.text(
          l10n.subscriptionTierDailyCreditsWithMultiplier('20,000', '20'),
        ),
        findsOneWidget,
      );
      expect(
        find.text(
          l10n.subscriptionTierDailyCreditsWithMultiplier('60,000', '60'),
        ),
        findsOneWidget,
      );
      expect(
        find.text(l10n.subscriptionTierDailyCredits('1,000')),
        findsOneWidget,
      );
    },
  );

  _testDesktop(
    'Stripe auto-renew card opens Customer Portal via Manage billing button',
    (tester) async {
      final launcher = FakeUrlLauncherPlatform();
      UrlLauncherPlatform.instance = launcher;
      final repo = _PortalFakeRepository(
        portalUrl: 'https://billing.stripe.com/session/test',
      );
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      await tester.pumpWidget(
        _harness(
          const SubscriptionScreen(),
          overrides: [
            subscriptionRepositoryProvider.overrideWithValue(repo),
            subscriptionStatusProvider.overrideWith(
              (ref) async => const SubscriptionStatus(
                subscriptionActive: true,
                subscriptionTier: SubscriptionTier.lite,
                autoRenew: AutoRenewBilling(
                  active: true,
                  provider: 'stripe',
                  status: 'active',
                  autoRenew: true,
                  cancelAtPeriodEnd: false,
                  interval: 'month',
                  amount: 3.99,
                  currency: 'SGD',
                  tier: 'lite',
                  currentPeriodEnd: '2026-08-01T00:00:00.000Z',
                ),
              ),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      final l10n = lookupAppLocalizations(const Locale('en'));
      final manageButton = find.text(l10n.subscriptionManageBilling);
      expect(manageButton, findsOneWidget);
      expect(
        find.text(l10n.subscriptionDailyCredits('20,000')),
        findsOneWidget,
      );

      await tester.tap(manageButton);
      await tester.pumpAndSettle();

      expect(repo.portalCalls, 1);
      expect(
        launcher.lastLaunchedUrl,
        'https://billing.stripe.com/session/test',
      );
      debugDefaultTargetPlatformOverride = null;
    },
  );

  _testDesktop(
    'Apple store-managed subscription shows store guidance without cancel API or catalog',
    (tester) async {
      final launcher = FakeUrlLauncherPlatform();
      UrlLauncherPlatform.instance = launcher;

      await tester.pumpWidget(
        _harness(
          const SubscriptionScreen(),
          overrides: [
            subscriptionStatusProvider.overrideWith(
              (ref) async => const SubscriptionStatus(
                subscriptionActive: true,
                subscriptionTier: SubscriptionTier.pro,
                autoRenew: AutoRenewBilling(
                  active: true,
                  provider: 'apple',
                  status: 'active',
                  autoRenew: false,
                  cancelAtPeriodEnd: true,
                  managementUrl: 'https://apps.apple.com/account/subscriptions',
                  currency: 'SGD',
                  interval: 'year',
                  tier: 'pro',
                  currentPeriodEnd: '2026-08-01T00:00:00.000Z',
                ),
              ),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      final l10n = lookupAppLocalizations(const Locale('en'));
      final storeName = l10n.subscriptionStoreApple;
      expect(
        find.text(l10n.subscriptionStoreManagedMessage(storeName)),
        findsOneWidget,
      );
      final manageButton = find.text(l10n.subscriptionManageInStore(storeName));
      expect(manageButton, findsOneWidget);
      expect(find.text(l10n.subscriptionAutoRenewCancel), findsNothing);
      expect(find.text(l10n.subscriptionManageBilling), findsNothing);

      await tester.tap(manageButton);
      await tester.pumpAndSettle();
      expect(
        launcher.lastLaunchedUrl,
        'https://apps.apple.com/account/subscriptions',
      );
    },
  );

  _testDesktop(
    'Google Play store-managed subscription shows store guidance without cancel API or catalog',
    (tester) async {
      final launcher = FakeUrlLauncherPlatform();
      UrlLauncherPlatform.instance = launcher;

      await tester.pumpWidget(
        _harness(
          const SubscriptionScreen(),
          overrides: [
            subscriptionStatusProvider.overrideWith(
              (ref) async => const SubscriptionStatus(
                subscriptionActive: true,
                subscriptionTier: SubscriptionTier.pro,
                autoRenew: AutoRenewBilling(
                  active: true,
                  provider: 'google_play',
                  status: 'active',
                  autoRenew: false,
                  cancelAtPeriodEnd: true,
                  managementUrl:
                      'https://play.google.com/store/account/subscriptions',
                  currency: 'SGD',
                  interval: 'year',
                  tier: 'pro',
                  currentPeriodEnd: '2026-08-01T00:00:00.000Z',
                ),
              ),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      final l10n = lookupAppLocalizations(const Locale('en'));
      final storeName = l10n.subscriptionStoreGooglePlay;
      expect(
        find.text(l10n.subscriptionStoreManagedMessage(storeName)),
        findsOneWidget,
      );
      final manageButton = find.text(l10n.subscriptionManageInStore(storeName));
      expect(manageButton, findsOneWidget);
      expect(find.text(l10n.subscriptionAutoRenewCancel), findsNothing);
      expect(find.text(l10n.subscriptionManageBilling), findsNothing);

      await tester.tap(manageButton);
      await tester.pumpAndSettle();
      expect(
        launcher.lastLaunchedUrl,
        'https://play.google.com/store/account/subscriptions',
      );
    },
  );

  testWidgets('storeIap platform hides Stripe Manage billing portal button', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      await tester.pumpWidget(
        _harness(
          const SubscriptionScreen(),
          overrides: [
            subscriptionStatusProvider.overrideWith(
              (ref) async => const SubscriptionStatus(
                subscriptionActive: true,
                subscriptionTier: SubscriptionTier.lite,
                autoRenew: AutoRenewBilling(
                  active: true,
                  provider: 'stripe',
                  status: 'active',
                  autoRenew: true,
                  cancelAtPeriodEnd: false,
                  interval: 'month',
                  amount: 3.99,
                  currency: 'SGD',
                  tier: 'lite',
                  currentPeriodEnd: '2026-08-01T00:00:00.000Z',
                ),
              ),
            ),
            storeProductsProvider.overrideWith(
              (ref) async => const <String, ProductDetails>{},
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      final l10n = lookupAppLocalizations(const Locale('en'));
      expect(find.text(l10n.subscriptionManageBilling), findsNothing);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  _testDesktop(
    'store-managed managementUrl rejects untrusted host or non-https and uses official fallback',
    (tester) async {
      final launcher = FakeUrlLauncherPlatform();
      UrlLauncherPlatform.instance = launcher;

      await tester.pumpWidget(
        _harness(
          const SubscriptionScreen(),
          overrides: [
            subscriptionStatusProvider.overrideWith(
              (ref) async => const SubscriptionStatus(
                subscriptionActive: true,
                subscriptionTier: SubscriptionTier.pro,
                autoRenew: AutoRenewBilling(
                  active: true,
                  provider: 'apple',
                  status: 'active',
                  autoRenew: false,
                  cancelAtPeriodEnd: true,
                  managementUrl: 'https://evil.example/subscriptions',
                  currency: 'SGD',
                  interval: 'year',
                  tier: 'pro',
                ),
              ),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      final l10n = lookupAppLocalizations(const Locale('en'));
      await tester.tap(
        find.text(l10n.subscriptionManageInStore(l10n.subscriptionStoreApple)),
      );
      await tester.pumpAndSettle();
      expect(
        launcher.lastLaunchedUrl,
        'https://apps.apple.com/account/subscriptions',
      );
    },
  );

  _testDesktop(
    'Lite auto-renew ending-soon notice interpolates Lite instead of Pro',
    (tester) async {
      await tester.pumpWidget(
        _harness(
          const SubscriptionScreen(),
          overrides: [
            subscriptionStatusProvider.overrideWith(
              (ref) async => const SubscriptionStatus(
                subscriptionActive: true,
                subscriptionTier: SubscriptionTier.lite,
                autoRenew: AutoRenewBilling(
                  active: true,
                  provider: 'stripe',
                  status: 'active',
                  autoRenew: false,
                  cancelAtPeriodEnd: true,
                  interval: 'month',
                  amount: 3.99,
                  tier: 'lite',
                  currentPeriodEnd: '2026-08-01T00:00:00.000Z',
                ),
              ),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      final l10n = lookupAppLocalizations(const Locale('en'));
      expect(
        find.text(
          l10n.subscriptionAutoRenewEndingSoon(l10n.subscriptionTierLiteName),
        ),
        findsOneWidget,
      );
    },
  );

  _testDesktop(
    'Lite auto-renew cancel dialog interpolates Lite instead of Pro',
    (tester) async {
      await tester.pumpWidget(
        _harness(
          const SubscriptionScreen(),
          overrides: [
            subscriptionStatusProvider.overrideWith(
              (ref) async => const SubscriptionStatus(
                subscriptionActive: true,
                subscriptionTier: SubscriptionTier.lite,
                autoRenew: AutoRenewBilling(
                  active: true,
                  provider: 'stripe',
                  status: 'active',
                  autoRenew: true,
                  cancelAtPeriodEnd: false,
                  interval: 'month',
                  amount: 3.99,
                  tier: 'lite',
                  currentPeriodEnd: '2026-08-01T00:00:00.000Z',
                ),
              ),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      final l10n = lookupAppLocalizations(const Locale('en'));
      await tester.tap(find.text(l10n.subscriptionAutoRenewCancel));
      await tester.pumpAndSettle();

      final dateLabel = DateFormat.yMMMMd('en')
          .format(DateTime.parse('2026-08-01T00:00:00.000Z').toLocal());
      expect(
        find.text(
          l10n.subscriptionAutoRenewCancelConfirmMessage(
            l10n.subscriptionTierLiteName,
            dateLabel,
          ),
        ),
        findsOneWidget,
      );
    },
  );

  _testDesktop(
    'tier catalog reserves EnjoyButton.brand strictly for Pro and uses primary for Lite',
    (tester) async {
      const fullPlans = [
        SubscriptionPlan(
          id: 'lite_m',
          tier: 'lite',
          interval: 'month',
          amount: 3.99,
        ),
        SubscriptionPlan(
          id: 'lite_y',
          tier: 'lite',
          interval: 'year',
          amount: 24.99,
        ),
        SubscriptionPlan(
          id: 'pro_m',
          tier: 'pro',
          interval: 'month',
          amount: 9.99,
        ),
        SubscriptionPlan(
          id: 'pro_y',
          tier: 'pro',
          interval: 'year',
          amount: 79.99,
        ),
      ];
      tester.view.physicalSize = const Size(1100, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _harness(
          const SubscriptionScreen(),
          plans: fullPlans,
          overrides: [
            subscriptionStatusProvider.overrideWith(
              (ref) async => const SubscriptionStatus(
                subscriptionActive: true,
                subscriptionTier: SubscriptionTier.free,
              ),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      final l10n = lookupAppLocalizations(const Locale('en'));
      final proBtn = tester.widget<EnjoyButton>(
        find.widgetWithText(EnjoyButton, l10n.subscriptionTierCatalogChoosePro),
      );
      final liteBtn = tester.widget<EnjoyButton>(
        find.widgetWithText(
          EnjoyButton,
          l10n.subscriptionTierCatalogChooseLite,
        ),
      );
      expect(proBtn.variant, EnjoyButtonVariant.brand);
      expect(liteBtn.variant, EnjoyButtonVariant.primary);
      expect(
        find.text(l10n.subscriptionTierCatalogMonthlyEquivalent(r'$6.67')),
        findsOneWidget,
      );
    },
  );
}

class _BalanceAuthCtrl extends AuthCtrl {
  _BalanceAuthCtrl(this._profile);

  final UserProfile _profile;

  @override
  Future<AuthState> build() async => AuthSignedIn(profile: _profile);
}

class _PortalFakeRepository extends SubscriptionRepository {
  _PortalFakeRepository({required this.portalUrl})
    : super(
        SubscriptionApi(
          ApiClient(
            httpClient: http.Client(),
            getBaseUrl: () async => 'https://enjoy.bot',
            getAccessToken: () async => null,
          ),
        ),
      );

  final String portalUrl;
  int portalCalls = 0;

  @override
  Future<String?> createPortalSession({String? returnUrl}) async {
    portalCalls++;
    return portalUrl;
  }
}
