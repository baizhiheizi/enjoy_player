import 'dart:async';

import 'package:enjoy_player/core/application/app_links.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/credits/application/credits_summary_provider.dart';
import 'package:enjoy_player/features/credits/domain/credits_summary.dart';
import 'package:enjoy_player/features/credits/presentation/credits_packages_card.dart';
import 'package:enjoy_player/features/subscription/application/store_iap_controller.dart';
import 'package:enjoy_player/features/subscription/application/subscription_status_provider.dart';
import 'package:enjoy_player/features/subscription/data/store_iap_client.dart';
import 'package:enjoy_player/features/subscription/domain/auto_renew_billing.dart';
import 'package:enjoy_player/features/subscription/domain/subscription_status.dart';
import 'package:enjoy_player/features/subscription/presentation/store_iap_host.dart';
import 'package:enjoy_player/features/subscription/presentation/subscription_screen.dart';
import 'package:enjoy_player/features/subscription/presentation/widgets/plans_unavailable_view.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

class _SignedInAuthCtrl extends AuthCtrl {
  @override
  Future<AuthState> build() async => const AuthSignedIn(
    profile: UserProfile(id: '42', email: 'a@b.com', name: 'Test', balance: 25),
  );
}

class _FakeUrlLauncherPlatform extends UrlLauncherPlatform {
  final List<String> launchedUrls = [];

  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    launchedUrls.add(url);
    return true;
  }

  @override
  Future<bool> canLaunch(String url) async => true;

  @override
  Future<void> closeWebView() async {}

  @override
  Future<bool> supportsMode(PreferredLaunchMode mode) async => true;

  @override
  Future<bool> supportsCloseForMode(PreferredLaunchMode mode) async => false;
}

class _StubStoreIapClient implements StoreIapClient {
  final StreamController<List<PurchaseDetails>> _stream =
      StreamController<List<PurchaseDetails>>.broadcast();

  int restoreCalls = 0;
  int buySubscriptionCalls = 0;
  int buyConsumableCalls = 0;
  String? lastProductId;

  @override
  Stream<List<PurchaseDetails>> get purchaseStream => _stream.stream;

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<ProductDetailsResponse> queryProductDetails(
    Set<String> identifiers,
  ) async {
    return ProductDetailsResponse(
      productDetails: _storeProducts.values.toList(),
      notFoundIDs: const [],
    );
  }

  @override
  Future<bool> buySubscription({
    required ProductDetails productDetails,
    required String applicationUserName,
    GooglePlayPurchaseDetails? oldSubscription,
    dynamic replacementMode,
  }) async {
    buySubscriptionCalls++;
    lastProductId = productDetails.id;
    return true;
  }

  @override
  Future<bool> buyConsumable({
    required ProductDetails productDetails,
    required String applicationUserName,
  }) async {
    buyConsumableCalls++;
    lastProductId = productDetails.id;
    return true;
  }

  @override
  Future<void> completePurchase(PurchaseDetails purchase) async {}

  @override
  Future<void> restorePurchases({String? applicationUserName}) async {
    restoreCalls++;
  }

  @override
  Future<GooglePlayPurchaseDetails?> findActiveGooglePlaySubscription({
    String? applicationUserName,
  }) async => null;

  void dispose() => unawaited(_stream.close());
}

final Map<String, ProductDetails> _storeProducts = {
  'enjoy_lite_monthly': ProductDetails(
    id: 'enjoy_lite_monthly',
    title: 'Lite Monthly',
    description: '',
    price: r'S$4.98',
    rawPrice: 4.98,
    currencyCode: 'SGD',
  ),
  'enjoy_lite_yearly': ProductDetails(
    id: 'enjoy_lite_yearly',
    title: 'Lite Yearly',
    description: '',
    price: r'S$29.98',
    rawPrice: 29.98,
    currencyCode: 'SGD',
  ),
  'enjoy_pro_monthly': ProductDetails(
    id: 'enjoy_pro_monthly',
    title: 'Pro Monthly',
    description: '',
    price: r'S$14.98',
    rawPrice: 14.98,
    currencyCode: 'SGD',
  ),
  'enjoy_pro_yearly': ProductDetails(
    id: 'enjoy_pro_yearly',
    title: 'Pro Yearly',
    description: '',
    price: r'S$149.98',
    rawPrice: 149.98,
    currencyCode: 'SGD',
  ),
  'enjoy_credits_starter': ProductDetails(
    id: 'enjoy_credits_starter',
    title: 'Starter',
    description: '',
    price: r'S$7.98',
    rawPrice: 7.98,
    currencyCode: 'SGD',
  ),
  'enjoy_credits_standard': ProductDetails(
    id: 'enjoy_credits_standard',
    title: 'Standard',
    description: '',
    price: r'S$22.98',
    rawPrice: 22.98,
    currencyCode: 'SGD',
  ),
  'enjoy_credits_pro': ProductDetails(
    id: 'enjoy_credits_pro',
    title: 'Pro Pack',
    description: '',
    price: r'S$74.98',
    rawPrice: 74.98,
    currencyCode: 'SGD',
  ),
};

const _summary = CreditsSummary(
  tier: 'free',
  dailyUsed: 0,
  dailyLimit: 1000,
  dailyRemaining: 1000,
  permanentAvailable: 0,
  resetAt: 0,
);

Widget _harness(
  Widget child, {
  required TargetPlatform platform,
  required _StubStoreIapClient client,
  SubscriptionStatus status = const SubscriptionStatus(
    subscriptionActive: false,
    subscriptionTier: SubscriptionTier.free,
    iapAccountToken: 'srv-token-42',
  ),
  List<Override> overrides = const [],
  Future<Map<String, ProductDetails>> Function(Ref ref)? storeProductsBuilder,
}) {
  debugDefaultTargetPlatformOverride = platform;
  final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF));
  return ProviderScope(
    overrides: [
      authCtrlProvider.overrideWith(_SignedInAuthCtrl.new),
      creditsSummaryProvider.overrideWith((ref) async => _summary),
      subscriptionStatusProvider.overrideWith((ref) async => status),
      storeIapClientProvider.overrideWithValue(client),
      storeProductsProvider.overrideWith(
        storeProductsBuilder ?? (ref) async => _storeProducts,
      ),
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'iOS storeIap subscription screen renders store prices, compliance links, and zero Stripe copy',
    (tester) async {
      final launcher = _FakeUrlLauncherPlatform();
      UrlLauncherPlatform.instance = launcher;
      final client = _StubStoreIapClient();
      addTearDown(client.dispose);

      await tester.pumpWidget(
        _harness(
          const StoreIapHost(child: SubscriptionScreen()),
          platform: TargetPlatform.iOS,
          client: client,
        ),
      );
      await tester.pumpAndSettle();

      final l10n = lookupAppLocalizations(const Locale('en'));
      expect(find.text(r'S$149.98'), findsOneWidget);
      expect(find.text(r'S$29.98'), findsOneWidget);
      expect(find.textContaining('Stripe'), findsNothing);
      expect(find.text(l10n.subscriptionBalanceToCreditsTitle), findsNothing);

      await tester.ensureVisible(find.text(l10n.subscriptionRestorePurchases));
      await tester.pumpAndSettle();
      expect(find.text(l10n.subscriptionRestorePurchases), findsOneWidget);
      expect(find.text(l10n.subscriptionManageSubscription), findsOneWidget);
      expect(
        find.text(l10n.subscriptionStoreAutoRenewDisclosure),
        findsOneWidget,
      );
      expect(find.text(l10n.subscriptionPrivacyPolicy), findsOneWidget);
      expect(find.text(l10n.subscriptionTermsOfUse), findsOneWidget);

      await tester.ensureVisible(find.text(l10n.subscriptionRestorePurchases));
      await tester.tap(find.text(l10n.subscriptionRestorePurchases));
      await tester.pumpAndSettle();
      expect(client.restoreCalls, 1);
      expect(find.text(l10n.subscriptionRestorePurchasesEmpty), findsOneWidget);

      await tester.ensureVisible(
        find.text(l10n.subscriptionManageSubscription),
      );
      await tester.tap(find.text(l10n.subscriptionManageSubscription));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text(l10n.subscriptionPrivacyPolicy));
      await tester.tap(find.text(l10n.subscriptionPrivacyPolicy));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text(l10n.subscriptionTermsOfUse));
      await tester.tap(find.text(l10n.subscriptionTermsOfUse));
      await tester.pumpAndSettle();

      expect(launcher.launchedUrls, [
        kAppleManageSubscriptionsUrl,
        kEnjoyPrivacyPolicyUrl,
        kEnjoyTermsOfServiceUrl,
      ]);

      debugDefaultTargetPlatformOverride = null;
    },
  );

  testWidgets(
    'Android storeIap shows Stripe conflict guard on active Stripe subscription and Manage subscription uses Google Play URL',
    (tester) async {
      final launcher = _FakeUrlLauncherPlatform();
      UrlLauncherPlatform.instance = launcher;
      final client = _StubStoreIapClient();
      addTearDown(client.dispose);

      await tester.pumpWidget(
        _harness(
          const SubscriptionScreen(),
          platform: TargetPlatform.android,
          client: client,
          status: const SubscriptionStatus(
            subscriptionActive: true,
            subscriptionTier: SubscriptionTier.lite,
            iapAccountToken: 'srv-token-42',
            autoRenew: AutoRenewBilling(
              active: true,
              provider: 'stripe',
              status: 'active',
              autoRenew: true,
              cancelAtPeriodEnd: false,
              tier: 'lite',
              interval: 'month',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final l10n = lookupAppLocalizations(const Locale('en'));
      expect(find.text(l10n.subscriptionManageBilling), findsNothing);
      expect(
        find.text(l10n.subscriptionStoreConflictStripeActive),
        findsOneWidget,
      );

      final chooseProButton = find.widgetWithText(
        FilledButton,
        l10n.subscriptionTierCatalogChoosePro,
      );
      expect(tester.widget<FilledButton>(chooseProButton).onPressed, isNull);

      await tester.ensureVisible(
        find.text(l10n.subscriptionManageSubscription),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.subscriptionManageSubscription));
      await tester.pumpAndSettle();
      expect(launcher.launchedUrls, [kGooglePlayManageSubscriptionsUrl]);

      debugDefaultTargetPlatformOverride = null;
    },
  );

  testWidgets(
    'storeIap CreditsPackagesCard displays store prices and initiates buyConsumable',
    (tester) async {
      final client = _StubStoreIapClient();
      addTearDown(client.dispose);

      await tester.pumpWidget(
        _harness(
          const Scaffold(
            body: SingleChildScrollView(child: CreditsPackagesCard()),
          ),
          platform: TargetPlatform.android,
          client: client,
        ),
      );
      await tester.pumpAndSettle();

      final l10n = lookupAppLocalizations(const Locale('en'));
      expect(find.text(l10n.creditsPackageTierStarter), findsOneWidget);
      expect(find.text(l10n.creditsPackageTierStandard), findsOneWidget);
      expect(find.text(l10n.creditsPackageTierPro), findsOneWidget);
      expect(find.text(r'S$7.98'), findsOneWidget);
      expect(find.text(r'S$22.98'), findsOneWidget);
      expect(find.text(r'S$74.98'), findsOneWidget);

      await tester.tap(find.text(l10n.creditsPackageBuy).first);
      await tester.pumpAndSettle();
      expect(
        find.text(l10n.creditsPackageConfirmMessage(r'S$7.98', '550,000')),
        findsOneWidget,
      );
      await tester.tap(find.text(l10n.creditsPackageConfirmAction));
      await tester.pumpAndSettle();

      expect(client.buyConsumableCalls, 1);
      expect(client.lastProductId, 'enjoy_credits_starter');

      debugDefaultTargetPlatformOverride = null;
    },
  );

  testWidgets(
    'iOS storeIap subscription screen renders PlansUnavailableView and footer when no subscription SKUs load',
    (tester) async {
      final client = _StubStoreIapClient();
      addTearDown(client.dispose);
      var attempts = 0;

      try {
        await tester.pumpWidget(
          _harness(
            const SubscriptionScreen(),
            platform: TargetPlatform.iOS,
            client: client,
            storeProductsBuilder: (ref) async {
              attempts++;
              return const <String, ProductDetails>{};
            },
          ),
        );
        await tester.pumpAndSettle();

        final l10n = lookupAppLocalizations(const Locale('en'));
        expect(find.byType(PlansUnavailableView), findsOneWidget);
        expect(find.text(l10n.subscriptionRestorePurchases), findsOneWidget);
        expect(find.text(l10n.subscriptionPrivacyPolicy), findsOneWidget);
        expect(find.text(l10n.subscriptionTermsOfUse), findsOneWidget);
        expect(attempts, 1);

        await tester.tap(find.text(l10n.retry));
        await tester.pumpAndSettle();
        expect(attempts, 2);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    },
  );
}
