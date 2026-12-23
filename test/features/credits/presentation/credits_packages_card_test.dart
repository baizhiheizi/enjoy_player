import 'dart:async';

import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/features/credits/application/credits_packages_provider.dart';
import 'package:enjoy_player/features/credits/application/credits_summary_provider.dart';
import 'package:enjoy_player/features/credits/domain/credits_package.dart';
import 'package:enjoy_player/features/credits/domain/credits_summary.dart';
import 'package:enjoy_player/features/credits/presentation/credits_packages_card.dart';
import 'package:enjoy_player/features/subscription/application/store_iap_controller.dart';
import 'package:enjoy_player/features/subscription/presentation/widgets/plans_unavailable_view.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _sgdPackages = [
  CreditsPackage(
    id: 'credits_starter',
    amount: '6.99',
    currency: 'SGD',
    credits: 700000,
    rate: CreditsTransferRate(usd: 1, credits: 100000),
    name: 'Starter',
  ),
  CreditsPackage(
    id: 'credits_standard',
    amount: '19.99',
    currency: 'SGD',
    credits: 2300000,
    rate: CreditsTransferRate(usd: 1, credits: 100000),
    name: 'Standard',
    bonusPercent: 15,
    recommended: true,
  ),
  CreditsPackage(
    id: 'credits_pro',
    amount: '64.99',
    currency: 'SGD',
    credits: 8125000,
    rate: CreditsTransferRate(usd: 1, credits: 100000),
    name: 'Pro Pack',
    bonusPercent: 25,
  ),
];

const _summary = CreditsSummary(
  tier: 'free',
  dailyUsed: 0,
  dailyLimit: 1000,
  dailyRemaining: 1000,
  permanentAvailable: 50000,
  resetAt: 0,
);

Widget _harness({
  TargetPlatform platform = TargetPlatform.linux,
  Future<Map<String, ProductDetails>>? storeProducts,
  Future<Map<String, ProductDetails>> Function(Ref ref)? storeProductsBuilder,
}) {
  debugDefaultTargetPlatformOverride = platform;
  final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF));
  return ProviderScope(
    overrides: [
      creditsPackagesProvider.overrideWith((ref) async => _sgdPackages),
      creditsSummaryProvider.overrideWith((ref) async => _summary),
      if (storeProductsBuilder != null)
        storeProductsProvider.overrideWith(storeProductsBuilder)
      else if (storeProducts != null)
        storeProductsProvider.overrideWith((ref) => storeProducts),
    ],
    child: MaterialApp(
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: ThemeData(
        colorScheme: scheme,
        useMaterial3: true,
        extensions: [EnjoyThemeTokens.build(scheme)],
      ),
      home: const Scaffold(
        body: SingleChildScrollView(child: CreditsPackagesCard()),
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('renders 3-tier SGD packages with names, bonus badges, and S\$', (
    tester,
  ) async {
    await tester.pumpWidget(_harness());
    await tester.pumpAndSettle();

    final l10n = lookupAppLocalizations(const Locale('en'));
    expect(find.text('Starter'), findsOneWidget);
    expect(find.text('Standard'), findsOneWidget);
    expect(find.text('Pro Pack'), findsOneWidget);
    expect(find.text(l10n.subscriptionTierCatalogRecommended), findsOneWidget);
    expect(find.text(l10n.creditsPackageBonusBadge('15')), findsOneWidget);
    expect(find.text(l10n.creditsPackageBonusBadge('25')), findsOneWidget);
    expect(find.text(r'S$6.99'), findsOneWidget);
    expect(find.text(r'S$19.99'), findsOneWidget);
    expect(find.text(r'S$64.99'), findsOneWidget);
    expect(find.textContaining('USD'), findsNothing);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('confirm dialog formats dynamic currency without USD suffix', (
    tester,
  ) async {
    await tester.pumpWidget(_harness());
    await tester.pumpAndSettle();

    final l10n = lookupAppLocalizations(const Locale('en'));
    await tester.tap(find.text(l10n.creditsPackageBuy).first);
    await tester.pumpAndSettle();

    expect(
      find.text(l10n.creditsPackageConfirmMessage(r'S$6.99', '700,000')),
      findsOneWidget,
    );
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('store platform hides unloaded SKUs without external checkout', (
    tester,
  ) async {
    final pending = Completer<Map<String, ProductDetails>>();
    await tester.pumpWidget(
      _harness(platform: TargetPlatform.android, storeProducts: pending.future),
    );
    await tester.pump();

    final l10n = lookupAppLocalizations(const Locale('en'));
    expect(find.text(l10n.creditsPackageBuy), findsNothing);
    expect(find.text(r'S$6.99'), findsNothing);
    expect(find.text(l10n.subscriptionMobilePurchaseTitle), findsNothing);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets(
    'storeMode renders PlansUnavailableView and retries when store products are empty',
    (tester) async {
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      var attempts = 0;
      await tester.pumpWidget(
        _harness(
          platform: TargetPlatform.iOS,
          storeProductsBuilder: (ref) async {
            attempts++;
            return const <String, ProductDetails>{};
          },
        ),
      );
      await tester.pumpAndSettle();

      final l10n = lookupAppLocalizations(const Locale('en'));
      expect(find.byType(PlansUnavailableView), findsOneWidget);
      expect(find.text(l10n.creditsPackageBuy), findsNothing);
      expect(attempts, 1);

      await tester.tap(find.text(l10n.retry));
      await tester.pumpAndSettle();

      expect(attempts, 2);
      expect(find.byType(PlansUnavailableView), findsOneWidget);
    },
  );

  testWidgets(
    'storeMode renders PlansUnavailableView when only non-consumable SKUs exist',
    (tester) async {
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      await tester.pumpWidget(
        _harness(
          platform: TargetPlatform.iOS,
          storeProductsBuilder: (ref) async => {
            'enjoy_pro_yearly': ProductDetails(
              id: 'enjoy_pro_yearly',
              title: 'Pro Yearly',
              description: '',
              price: r'$99.99',
              rawPrice: 99.99,
              currencyCode: 'USD',
            ),
          },
        ),
      );
      await tester.pumpAndSettle();

      final l10n = lookupAppLocalizations(const Locale('en'));
      expect(find.byType(PlansUnavailableView), findsOneWidget);
      expect(find.text(l10n.creditsPackageBuy), findsNothing);
    },
  );

  testWidgets(
    'storeMode renders PlansUnavailableView and retries when storeProductsProvider errors',
    (tester) async {
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      var attempts = 0;
      await tester.pumpWidget(
        _harness(
          platform: TargetPlatform.iOS,
          storeProductsBuilder: (ref) async {
            attempts++;
            throw StateError('store_unavailable');
          },
        ),
      );
      await tester.pumpAndSettle();

      final l10n = lookupAppLocalizations(const Locale('en'));
      expect(find.byType(PlansUnavailableView), findsOneWidget);
      expect(find.text(l10n.creditsPackageBuy), findsNothing);
      expect(attempts, 1);

      await tester.tap(find.text(l10n.retry));
      await tester.pumpAndSettle();

      expect(attempts, 2);
      expect(find.byType(PlansUnavailableView), findsOneWidget);
    },
  );
}
