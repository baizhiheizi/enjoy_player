import 'dart:async';

import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_selection_controls.dart';
import 'package:enjoy_player/core/theme/widgets/sheet_drag_handle.dart';
import 'package:enjoy_player/domain/subscription_tier.dart';
import 'package:enjoy_player/features/subscription/application/subscription_plans_provider.dart';
import 'package:enjoy_player/features/subscription/application/subscription_purchase_provider.dart';
import 'package:enjoy_player/features/subscription/application/subscription_status_provider.dart';
import 'package:enjoy_player/features/subscription/domain/auto_renew_billing.dart';
import 'package:enjoy_player/features/subscription/domain/subscription_plan.dart';
import 'package:enjoy_player/features/subscription/domain/subscription_status.dart';
import 'package:enjoy_player/features/subscription/presentation/widgets/auto_renew_plan_sheet.dart';
import 'package:enjoy_player/features/subscription/presentation/widgets/payment_path_selector.dart';
import 'package:enjoy_player/features/subscription/presentation/widgets/purchase_panels.dart';
import 'package:enjoy_player/features/subscription/presentation/widgets/tier_catalog.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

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

class _IdlePurchaseCtrl extends SubscriptionPurchaseCtrl {
  @override
  AsyncValue<void> build() => const AsyncData(null);
}

Widget _harness({
  required List<Override> overrides,
  required Widget child,
  TargetPlatform platform = TargetPlatform.linux,
}) {
  debugDefaultTargetPlatformOverride = platform;
  final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF));
  return ProviderScope(
    overrides: [
      subscriptionPurchaseCtrlProvider.overrideWith(_IdlePurchaseCtrl.new),
      ...overrides,
    ],
    child: MaterialApp(
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: ThemeData(
        colorScheme: scheme,
        useMaterial3: true,
        extensions: [EnjoyThemeTokens.build(scheme)],
      ),
      home: child,
    ),
  );
}

/// A scaffold with a button that opens the unified purchase sheet at the
/// chosen [interval] (defaults to monthly).
class _SheetLauncher extends StatelessWidget {
  const _SheetLauncher({
    this.tier = SubscriptionTier.pro,
    this.interval = CatalogInterval.month,
  });

  final SubscriptionTier tier;
  final CatalogInterval interval;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: ElevatedButton(
          onPressed: () =>
              showUnifiedPurchaseSheet(context, tier: tier, interval: interval),
          child: const Text('Open Sheet'),
        ),
      ),
    );
  }
}

void _resetPlatform() {
  debugDefaultTargetPlatformOverride = null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('UnifiedPurchaseSheet', () {
    testWidgets('shows unified title and both payment options', (tester) async {
      await tester.pumpWidget(
        _harness(
          overrides: [
            subscriptionPlansProvider.overrideWith((ref) async => _testPlans),
            subscriptionStatusProvider.overrideWith(
              (ref) async => const SubscriptionStatus(
                subscriptionActive: false,
                subscriptionTier: SubscriptionTier.free,
              ),
            ),
          ],
          child: const _SheetLauncher(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open Sheet'));
      await tester.pumpAndSettle();

      final l10n = lookupAppLocalizations(const Locale('en'));

      expect(
        find.text(
          l10n.subscriptionPurchaseModalUnifiedTitle(
            l10n.subscriptionTierProName,
            l10n.subscriptionAutoRenewMonthly,
          ),
        ),
        findsOneWidget,
      );

      expect(
        find.text(l10n.subscriptionPurchaseModalOptionAutoRenew),
        findsOneWidget,
      );
      expect(
        find.text(l10n.subscriptionPurchaseModalOptionPrepaid),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
      _resetPlatform();
    });

    testWidgets('auto-renew is the default-selected path with CTA visible', (
      tester,
    ) async {
      await tester.pumpWidget(
        _harness(
          overrides: [
            subscriptionPlansProvider.overrideWith((ref) async => _testPlans),
            subscriptionStatusProvider.overrideWith(
              (ref) async => const SubscriptionStatus(
                subscriptionActive: false,
                subscriptionTier: SubscriptionTier.free,
              ),
            ),
          ],
          child: const _SheetLauncher(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open Sheet'));
      await tester.pumpAndSettle();

      final l10n = lookupAppLocalizations(const Locale('en'));

      expect(
        find.text(l10n.subscriptionPurchaseModalSubscribeAutoRenewCta),
        findsOneWidget,
      );

      expect(find.text(l10n.subscriptionPurchaseDuration), findsNothing);

      expect(tester.takeException(), isNull);
      _resetPlatform();
    });

    testWidgets('yearly auto-renew card prices per year, not per month', (
      tester,
    ) async {
      await tester.pumpWidget(
        _harness(
          overrides: [
            subscriptionPlansProvider.overrideWith((ref) async => _testPlans),
            subscriptionStatusProvider.overrideWith(
              (ref) async => const SubscriptionStatus(
                subscriptionActive: false,
                subscriptionTier: SubscriptionTier.free,
              ),
            ),
          ],
          child: const _SheetLauncher(interval: CatalogInterval.year),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open Sheet'));
      await tester.pumpAndSettle();

      final l10n = lookupAppLocalizations(const Locale('en'));

      expect(
        find.text(
          '${l10n.subscriptionAutoRenewPriceYear(r'$79.99')}'
          ' · ${l10n.subscriptionAutoRenewYearly}',
        ),
        findsOneWidget,
      );
      expect(
        find.text(
          '${l10n.subscriptionAutoRenewPriceMonth(r'$79.99')}'
          ' · ${l10n.subscriptionAutoRenewYearly}',
        ),
        findsNothing,
      );

      expect(tester.takeException(), isNull);
      _resetPlatform();
    });

    testWidgets(
      'switching to pay-once reveals prepaid duration + processor controls',
      (tester) async {
        await tester.pumpWidget(
          _harness(
            overrides: [
              subscriptionPlansProvider.overrideWith((ref) async => _testPlans),
              subscriptionStatusProvider.overrideWith(
                (ref) async => const SubscriptionStatus(
                  subscriptionActive: false,
                  subscriptionTier: SubscriptionTier.free,
                ),
              ),
            ],
            child: const _SheetLauncher(),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Open Sheet'));
        await tester.pumpAndSettle();

        final l10n = lookupAppLocalizations(const Locale('en'));

        await tester.tap(
          find.text(l10n.subscriptionPurchaseModalOptionPrepaid),
        );
        await tester.pumpAndSettle();

        expect(find.text(l10n.subscriptionPurchaseDuration), findsOneWidget);
        expect(
          find.text(l10n.subscriptionPurchasePaymentMethod),
          findsOneWidget,
        );
        expect(find.text(l10n.subscriptionContinueToPayment), findsOneWidget);

        expect(tester.takeException(), isNull);
        _resetPlatform();
      },
    );

    testWidgets(
      'shows active auto-renew warning + disables auto-renew CTA when active',
      (tester) async {
        await tester.pumpWidget(
          _harness(
            overrides: [
              subscriptionPlansProvider.overrideWith((ref) async => _testPlans),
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
                  ),
                ),
              ),
            ],
            child: const _SheetLauncher(),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Open Sheet'));
        await tester.pumpAndSettle();

        final l10n = lookupAppLocalizations(const Locale('en'));

        expect(
          find.text(l10n.subscriptionPurchaseModalAutoRenewActiveWarning),
          findsOneWidget,
        );

        final cta = find.text(
          l10n.subscriptionPurchaseModalSubscribeAutoRenewCta,
        );
        expect(cta, findsOneWidget);
        final widget = tester.widget<FilledButton>(
          find.ancestor(of: cta, matching: find.byType(FilledButton)).first,
        );
        expect(widget.onPressed, isNull);

        expect(tester.takeException(), isNull);
        _resetPlatform();
      },
    );

    testWidgets('shows loading indicator while plans load', (tester) async {
      final completer = Completer<List<SubscriptionPlan>>();
      addTearDown(() {
        if (!completer.isCompleted) completer.complete(_testPlans);
      });

      await tester.pumpWidget(
        _harness(
          overrides: [
            subscriptionPlansProvider.overrideWith((ref) => completer.future),
            subscriptionStatusProvider.overrideWith(
              (ref) async => const SubscriptionStatus(
                subscriptionActive: false,
                subscriptionTier: SubscriptionTier.free,
              ),
            ),
          ],
          child: const _SheetLauncher(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open Sheet'));
      await tester.pump();

      expect(find.byType(LoadingIcon), findsWidgets);

      expect(tester.takeException(), isNull);
      _resetPlatform();
    });

    testWidgets('shows unavailable message when plans list is empty', (
      tester,
    ) async {
      await tester.pumpWidget(
        _harness(
          overrides: [
            subscriptionPlansProvider.overrideWith(
              (ref) async => const <SubscriptionPlan>[],
            ),
            subscriptionStatusProvider.overrideWith(
              (ref) async => const SubscriptionStatus(
                subscriptionActive: false,
                subscriptionTier: SubscriptionTier.free,
              ),
            ),
          ],
          child: const _SheetLauncher(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open Sheet'));
      await tester.pumpAndSettle();

      final l10n = lookupAppLocalizations(const Locale('en'));
      expect(
        find.text(l10n.subscriptionAutoRenewPlansUnavailable),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
      _resetPlatform();
    });

    testWidgets(
      'auto-renew falls back to a skeleton when no matching plan is loaded',
      (tester) async {
        const yearlyOnly = [
          SubscriptionPlan(
            id: 'plan_yearly',
            tier: 'pro',
            interval: 'year',
            amount: 79.99,
          ),
        ];
        await tester.pumpWidget(
          _harness(
            overrides: [
              subscriptionPlansProvider.overrideWith((ref) async => yearlyOnly),
              subscriptionStatusProvider.overrideWith(
                (ref) async => const SubscriptionStatus(
                  subscriptionActive: false,
                  subscriptionTier: SubscriptionTier.free,
                ),
              ),
            ],
            child: const _SheetLauncher(interval: CatalogInterval.month),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Open Sheet'));
        await tester.pumpAndSettle();

        final l10n = lookupAppLocalizations(const Locale('en'));
        final cta = find.text(
          l10n.subscriptionPurchaseModalSubscribeAutoRenewCta,
        );
        expect(cta, findsOneWidget);
        final widget = tester.widget<FilledButton>(
          find.ancestor(of: cta, matching: find.byType(FilledButton)).first,
        );
        expect(widget.onPressed, isNull);

        expect(
          find.text(l10n.subscriptionAutoRenewPriceMonth(r'$9.99')),
          findsNothing,
        );
        expect(
          find.text(l10n.subscriptionAutoRenewPriceMonth(r'$99.99')),
          findsNothing,
        );

        expect(tester.takeException(), isNull);
        _resetPlatform();
      },
    );

    testWidgets(
      'mobile platform surfaces coming-soon dialog instead of sheet',
      (tester) async {
        await tester.pumpWidget(
          _harness(
            platform: TargetPlatform.iOS,
            overrides: [
              subscriptionPlansProvider.overrideWith((ref) async => _testPlans),
              subscriptionStatusProvider.overrideWith(
                (ref) async => const SubscriptionStatus(
                  subscriptionActive: false,
                  subscriptionTier: SubscriptionTier.free,
                ),
              ),
            ],
            child: const _SheetLauncher(),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Open Sheet'));
        await tester.pumpAndSettle();

        final l10n = lookupAppLocalizations(const Locale('en'));
        expect(find.text(l10n.subscriptionMobilePurchaseTitle), findsOneWidget);
        expect(
          find.text(
            l10n.subscriptionPurchaseModalUnifiedTitle(
              l10n.subscriptionTierProName,
              l10n.subscriptionAutoRenewMonthly,
            ),
          ),
          findsNothing,
        );

        _resetPlatform();
      },
    );

    testWidgets('renders SGD prices unambiguously in sheet and prepaid total', (
      tester,
    ) async {
      const sgdPlans = [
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
          overrides: [
            subscriptionPlansProvider.overrideWith((ref) async => sgdPlans),
            subscriptionStatusProvider.overrideWith(
              (ref) async => const SubscriptionStatus(
                subscriptionActive: false,
                subscriptionTier: SubscriptionTier.free,
              ),
            ),
          ],
          child: const _SheetLauncher(interval: CatalogInterval.year),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open Sheet'));
      await tester.pumpAndSettle();

      final l10n = lookupAppLocalizations(const Locale('en'));
      expect(
        find.text(
          '${l10n.subscriptionAutoRenewPriceYear(r'S$126.99')}'
          ' · ${l10n.subscriptionAutoRenewYearly}',
        ),
        findsOneWidget,
      );

      await tester.tap(find.text(l10n.subscriptionPurchaseModalOptionPrepaid));
      await tester.pumpAndSettle();

      expect(
        find.text(l10n.subscriptionTotalPrice(r'S$155.88')),
        findsOneWidget,
      );
      _resetPlatform();
    });

    testWidgets('lite prepaid enforces minimum 3 months and hides 1 month', (
      tester,
    ) async {
      const litePlans = [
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
      ];

      await tester.pumpWidget(
        _harness(
          overrides: [
            subscriptionPlansProvider.overrideWith((ref) async => litePlans),
            subscriptionStatusProvider.overrideWith(
              (ref) async => const SubscriptionStatus(
                subscriptionActive: false,
                subscriptionTier: SubscriptionTier.free,
              ),
            ),
          ],
          child: const _SheetLauncher(
            tier: SubscriptionTier.lite,
            interval: CatalogInterval.month,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open Sheet'));
      await tester.pumpAndSettle();

      final l10n = lookupAppLocalizations(const Locale('en'));
      await tester.tap(find.text(l10n.subscriptionPurchaseModalOptionPrepaid));
      await tester.pumpAndSettle();

      expect(find.text(l10n.subscriptionPurchaseOneMonth), findsNothing);
      expect(find.text(l10n.subscriptionPurchaseOneSeason), findsOneWidget);
      expect(
        find.text(l10n.subscriptionTotalPrice(r'S$11.97')),
        findsOneWidget,
      );

      _resetPlatform();
    });

    testWidgets(
      'desktop modal renders close button, sunk+line callout, EnjoyRadioDot without nested EnjoyCard, and disables Continue on invalid custom months',
      (tester) async {
        tester.view.physicalSize = const Size(1100, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          _harness(
            overrides: [
              subscriptionPlansProvider.overrideWith((ref) async => _testPlans),
              subscriptionStatusProvider.overrideWith(
                (ref) async => const SubscriptionStatus(
                  subscriptionActive: false,
                  subscriptionTier: SubscriptionTier.free,
                ),
              ),
            ],
            child: const _SheetLauncher(),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Open Sheet'));
        await tester.pumpAndSettle();

        expect(find.byType(PaddedSheetDragHandle), findsNothing);
        expect(find.byIcon(EnjoyIcons.close), findsOneWidget);
        expect(find.byType(EnjoyRadioDot), findsNWidgets(2));
        expect(
          find.descendant(
            of: find.byType(PaymentOptionCard),
            matching: find.byType(EnjoyCard),
          ),
          findsNothing,
        );

        final callout = tester.widget<DecoratedBox>(
          find.byKey(const ValueKey('auto-renew-provider-callout')),
        );
        final t = EnjoyThemeTokens.of(
          tester.element(
            find.byKey(const ValueKey('auto-renew-provider-callout')),
          ),
        );
        final calloutDec = callout.decoration as ShapeDecoration;
        expect(calloutDec.color, t.sunk);

        final l10n = lookupAppLocalizations(const Locale('en'));
        await tester.tap(
          find.text(l10n.subscriptionPurchaseModalOptionPrepaid),
        );
        await tester.pumpAndSettle();

        final totalBox = tester.widget<DecoratedBox>(
          find.byKey(const ValueKey('prepaid-total-summary')),
        );
        expect((totalBox.decoration as ShapeDecoration).color, t.sunk);

        await tester.tap(find.text(l10n.subscriptionPurchaseCustomDuration));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), '99');
        await tester.pumpAndSettle();

        final continueBtn = tester.widget<EnjoyButton>(
          find.widgetWithText(EnjoyButton, l10n.subscriptionContinueToPayment),
        );
        expect(continueBtn.onPressed, isNull);

        _resetPlatform();
      },
    );

    testWidgets('compact mobile sheet shows drag handle', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _harness(
          overrides: [
            subscriptionPlansProvider.overrideWith((ref) async => _testPlans),
            subscriptionStatusProvider.overrideWith(
              (ref) async => const SubscriptionStatus(
                subscriptionActive: false,
                subscriptionTier: SubscriptionTier.free,
              ),
            ),
          ],
          child: const _SheetLauncher(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open Sheet'));
      await tester.pumpAndSettle();

      expect(find.byType(PaddedSheetDragHandle), findsOneWidget);
      expect(find.byIcon(EnjoyIcons.close), findsNothing);
      _resetPlatform();
    });

    testWidgets(
      'busy AutoRenewPanel LoadingIcon inherits IconTheme instead of hardcoding white',
      (tester) async {
        await tester.pumpWidget(
          _harness(
            overrides: const [],
            child: Scaffold(
              body: AutoRenewPanel(
                busy: true,
                blocked: false,
                plan: _testPlans.first,
                onSubscribe: null,
              ),
            ),
          ),
        );
        await tester.pump();

        final spinner = tester.widget<LoadingIcon>(find.byType(LoadingIcon));
        expect(spinner.color, isNull);
        _resetPlatform();
      },
    );
  });
}
