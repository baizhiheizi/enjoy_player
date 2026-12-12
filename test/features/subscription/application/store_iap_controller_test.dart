import 'dart:async';

import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/core/ids/enjoy_ids.dart';
import 'package:enjoy_player/data/api/api_client.dart';
import 'package:enjoy_player/data/api/services/iap_api.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/credits/application/credits_summary_provider.dart';
import 'package:enjoy_player/features/credits/domain/credits_summary.dart';
import 'package:enjoy_player/features/subscription/application/store_iap_controller.dart';
import 'package:enjoy_player/features/subscription/application/subscription_status_provider.dart';
import 'package:enjoy_player/features/subscription/application/tier_reconcile_provider.dart';
import 'package:enjoy_player/features/subscription/data/iap_repository.dart';
import 'package:enjoy_player/features/subscription/data/store_iap_client.dart';
import 'package:enjoy_player/features/subscription/domain/auto_renew_billing.dart';
import 'package:enjoy_player/features/subscription/domain/iap_verify_result.dart';
import 'package:enjoy_player/features/subscription/domain/subscription_status.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';

class _SignedInAuthCtrl extends AuthCtrl {
  _SignedInAuthCtrl(this._profile);
  final UserProfile _profile;

  @override
  Future<AuthState> build() async => AuthSignedIn(profile: _profile);
}

class _SpyTierReconcileCtrl extends TierReconcileCtrl {
  int eagerCalls = 0;
  int normalCalls = 0;

  @override
  void build() {}

  @override
  Future<bool?> reconcile({bool eager = false}) async {
    if (eager) {
      eagerCalls++;
    } else {
      normalCalls++;
    }
    return true;
  }
}

class _FakeStoreIapClient implements StoreIapClient {
  final StreamController<List<PurchaseDetails>> _stream =
      StreamController<List<PurchaseDetails>>.broadcast();

  bool available = true;
  int isAvailableCalls = 0;
  int queryCalls = 0;
  int buySubscriptionCalls = 0;
  int buyConsumableCalls = 0;
  int completeCalls = 0;
  int restoreCalls = 0;
  String? lastApplicationUserName;
  GooglePlayPurchaseDetails? oldSubscriptionToReturn;
  GooglePlayPurchaseDetails? lastOldSubscription;
  ReplacementMode? lastReplacementMode;
  List<ProductDetails> productsToReturn = const [];

  @override
  Stream<List<PurchaseDetails>> get purchaseStream => _stream.stream;

  void emit(List<PurchaseDetails> purchases) => _stream.add(purchases);

  @override
  Future<bool> isAvailable() async {
    isAvailableCalls++;
    return available;
  }

  @override
  Future<ProductDetailsResponse> queryProductDetails(
    Set<String> identifiers,
  ) async {
    queryCalls++;
    return ProductDetailsResponse(
      productDetails: productsToReturn,
      notFoundIDs: const [],
    );
  }

  @override
  Future<bool> buySubscription({
    required ProductDetails productDetails,
    required String applicationUserName,
    GooglePlayPurchaseDetails? oldSubscription,
    ReplacementMode? replacementMode,
  }) async {
    buySubscriptionCalls++;
    lastApplicationUserName = applicationUserName;
    lastOldSubscription = oldSubscription;
    lastReplacementMode = replacementMode;
    return true;
  }

  @override
  Future<bool> buyConsumable({
    required ProductDetails productDetails,
    required String applicationUserName,
  }) async {
    buyConsumableCalls++;
    lastApplicationUserName = applicationUserName;
    return true;
  }

  @override
  Future<void> completePurchase(PurchaseDetails purchase) async {
    completeCalls++;
  }

  @override
  Future<void> restorePurchases({String? applicationUserName}) async {
    restoreCalls++;
    lastApplicationUserName = applicationUserName;
  }

  @override
  Future<GooglePlayPurchaseDetails?> findActiveGooglePlaySubscription({
    String? applicationUserName,
  }) async {
    lastApplicationUserName = applicationUserName;
    return oldSubscriptionToReturn;
  }

  void dispose() {
    unawaited(_stream.close());
  }
}

class _FakeIapRepository extends IapRepository {
  _FakeIapRepository()
    : super(
        IapApi(
          ApiClient(
            httpClient: http.Client(),
            getBaseUrl: () async => 'https://enjoy.bot',
            getAccessToken: () async => null,
          ),
        ),
      );

  IapVerifyResult? nextAppleResult;
  IapVerifyResult? nextPlayResult;
  Object? nextError;
  int appleCalls = 0;
  int playCalls = 0;
  String? lastKind;

  @override
  Future<IapVerifyResult> verifyApple({
    String? signedTransaction,
    String? transactionId,
    String? productId,
  }) async {
    appleCalls++;
    if (nextError != null) throw nextError!;
    return nextAppleResult!;
  }

  @override
  Future<IapVerifyResult> verifyGooglePlay({
    required String productId,
    required String purchaseToken,
    String? kind,
  }) async {
    playCalls++;
    lastKind = kind;
    if (nextError != null) throw nextError!;
    return nextPlayResult!;
  }
}

ProductDetails _product(String id, {double rawPrice = 12.99}) => ProductDetails(
  id: id,
  title: id,
  description: '',
  price: 'S\$$rawPrice',
  rawPrice: rawPrice,
  currencyCode: 'SGD',
);

PurchaseDetails _purchase({
  required String productId,
  required PurchaseStatus status,
  String? purchaseId = 'tx-1',
  String token = 'token-or-jws',
  bool pendingComplete = true,
}) {
  return PurchaseDetails(
    purchaseID: purchaseId,
    productID: productId,
    verificationData: PurchaseVerificationData(
      localVerificationData: token,
      serverVerificationData: token,
      source: 'test',
    ),
    transactionDate: '1700000000000',
    status: status,
  )..pendingCompletePurchase = pendingComplete;
}

GooglePlayPurchaseDetails _oldPlaySubscription(String productId) {
  const wrapper = PurchaseWrapper(
    orderId: 'GPA.OLD',
    packageName: 'ai.enjoy.player',
    purchaseTime: 1700000000,
    purchaseToken: 'old-token',
    signature: 'sig',
    products: ['enjoy_lite_monthly'],
    isAutoRenewing: true,
    originalJson: '{}',
    isAcknowledged: true,
    purchaseState: PurchaseStateWrapper.purchased,
  );
  return GooglePlayPurchaseDetails(
    purchaseID: wrapper.orderId,
    productID: productId,
    verificationData: PurchaseVerificationData(
      localVerificationData: '{}',
      serverVerificationData: 'old-token',
      source: 'google_play',
    ),
    transactionDate: '1700000000',
    billingClientPurchase: wrapper,
    status: PurchaseStatus.purchased,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
  });

  group('StoreIapCtrl channel gating', () {
    test('is a complete no-op on externalCheckout platforms', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      final client = _FakeStoreIapClient();
      addTearDown(client.dispose);
      final container = ProviderContainer(
        overrides: [storeIapClientProvider.overrideWithValue(client)],
      );
      addTearDown(container.dispose);

      await container.read(storeIapCtrlProvider.notifier).ensureStarted();
      final products = await container.read(storeProductsProvider.future);

      expect(client.isAvailableCalls, 0);
      expect(client.queryCalls, 0);
      expect(products, isEmpty);
    });
  });

  group('StoreIapCtrl on storeIap platforms', () {
    test(
      'passes deterministic UUIDv5 accountToken on purchase and restore',
      () async {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        final client = _FakeStoreIapClient();
        final repo = _FakeIapRepository();
        addTearDown(client.dispose);
        final container = ProviderContainer(
          overrides: [
            authCtrlProvider.overrideWith(
              () => _SignedInAuthCtrl(
                const UserProfile(id: '42', email: 'a@b.com', name: 'Test'),
              ),
            ),
            subscriptionStatusProvider.overrideWith(
              (ref) async => const SubscriptionStatus(
                subscriptionActive: false,
                subscriptionTier: SubscriptionTier.free,
              ),
            ),
            storeIapClientProvider.overrideWithValue(client),
            iapRepositoryProvider.overrideWithValue(repo),
          ],
        );
        addTearDown(container.dispose);

        await container.read(authCtrlProvider.future);
        await container.read(subscriptionStatusProvider.future);

        final expectedToken = enjoyIapAccountToken('42');
        await container
            .read(storeIapCtrlProvider.notifier)
            .purchaseSubscription(product: _product('enjoy_pro_yearly'));

        expect(client.buySubscriptionCalls, 1);
        expect(client.lastApplicationUserName, expectedToken);

        await container.read(storeIapCtrlProvider.notifier).restorePurchases();
        expect(client.restoreCalls, 1);
        expect(client.lastApplicationUserName, expectedToken);
      },
    );

    test(
      'blocks store subscription when active Stripe subscription exists, allows consumables',
      () async {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        final client = _FakeStoreIapClient();
        addTearDown(client.dispose);
        final container = ProviderContainer(
          overrides: [
            authCtrlProvider.overrideWith(
              () => _SignedInAuthCtrl(
                const UserProfile(id: '42', email: 'a@b.com', name: 'Test'),
              ),
            ),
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
                  tier: 'lite',
                  interval: 'month',
                ),
              ),
            ),
            storeIapClientProvider.overrideWithValue(client),
          ],
        );
        addTearDown(container.dispose);

        await container.read(authCtrlProvider.future);
        await container.read(subscriptionStatusProvider.future);

        await expectLater(
          container
              .read(storeIapCtrlProvider.notifier)
              .purchaseSubscription(product: _product('enjoy_pro_yearly')),
          throwsA(isA<SubscriptionConflictFailure>()),
        );
        expect(client.buySubscriptionCalls, 0);
        expect(
          container.read(storeIapCtrlProvider).notice?.kind,
          StoreIapNoticeKind.stripeConflict,
        );

        await container
            .read(storeIapCtrlProvider.notifier)
            .purchaseConsumable(product: _product('enjoy_credits_starter'));
        expect(client.buyConsumableCalls, 1);
      },
    );

    test(
      'Android upgrade/downgrade passes ChangeSubscriptionParam with ReplacementMode',
      () async {
        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        final client = _FakeStoreIapClient()
          ..oldSubscriptionToReturn = _oldPlaySubscription(
            'enjoy_lite_monthly',
          );
        addTearDown(client.dispose);
        final container = ProviderContainer(
          overrides: [
            authCtrlProvider.overrideWith(
              () => _SignedInAuthCtrl(
                const UserProfile(id: '42', email: 'a@b.com', name: 'Test'),
              ),
            ),
            subscriptionStatusProvider.overrideWith(
              (ref) async => const SubscriptionStatus(
                subscriptionActive: true,
                subscriptionTier: SubscriptionTier.lite,
                autoRenew: AutoRenewBilling(
                  active: true,
                  provider: 'google_play',
                  status: 'active',
                  autoRenew: true,
                  cancelAtPeriodEnd: false,
                  tier: 'lite',
                  interval: 'month',
                ),
              ),
            ),
            storeIapClientProvider.overrideWithValue(client),
          ],
        );
        addTearDown(container.dispose);

        await container.read(authCtrlProvider.future);
        await container.read(subscriptionStatusProvider.future);

        await container
            .read(storeIapCtrlProvider.notifier)
            .purchaseSubscription(product: _product('enjoy_pro_yearly'));

        expect(client.lastOldSubscription?.productID, 'enjoy_lite_monthly');
        expect(client.lastReplacementMode, ReplacementMode.withTimeProration);

        client.oldSubscriptionToReturn = _oldPlaySubscription(
          'enjoy_pro_yearly',
        );
        await container
            .read(storeIapCtrlProvider.notifier)
            .purchaseSubscription(product: _product('enjoy_lite_monthly'));
        expect(client.lastReplacementMode, ReplacementMode.deferred);
      },
    );

    test(
      'calls completePurchase and reconciles ONLY after backend 200',
      () async {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        final client = _FakeStoreIapClient();
        final repo = _FakeIapRepository()
          ..nextAppleResult = const IapVerifyResult(
            kind: 'subscription',
            productId: 'enjoy_pro_yearly',
            transactionId: 'tx-1',
          );
        final reconcileSpy = _SpyTierReconcileCtrl();
        var summaryFetchCount = 0;
        addTearDown(client.dispose);

        final container = ProviderContainer(
          overrides: [
            authCtrlProvider.overrideWith(
              () => _SignedInAuthCtrl(
                const UserProfile(id: '42', email: 'a@b.com', name: 'Test'),
              ),
            ),
            storeIapClientProvider.overrideWithValue(client),
            iapRepositoryProvider.overrideWithValue(repo),
            tierReconcileCtrlProvider.overrideWith(() => reconcileSpy),
            creditsSummaryProvider.overrideWith((ref) async {
              summaryFetchCount++;
              return const CreditsSummary(
                tier: 'pro',
                dailyUsed: 0,
                dailyLimit: 60000,
                dailyRemaining: 60000,
                permanentAvailable: 0,
                resetAt: 0,
              );
            }),
          ],
        );
        addTearDown(container.dispose);

        await container.read(authCtrlProvider.future);
        await container.read(creditsSummaryProvider.future);
        expect(summaryFetchCount, 1);

        await container.read(storeIapCtrlProvider.notifier).ensureStarted();
        client.emit([
          _purchase(
            productId: 'enjoy_pro_yearly',
            status: PurchaseStatus.purchased,
          ),
        ]);
        await Future<void>.delayed(Duration.zero);
        await Future<void>.delayed(Duration.zero);

        expect(repo.appleCalls, 1);
        expect(client.completeCalls, 1);
        expect(reconcileSpy.eagerCalls, 1);
        await container.read(creditsSummaryProvider.future);
        expect(summaryFetchCount, 2);
        expect(
          container.read(storeIapCtrlProvider).notice?.kind,
          StoreIapNoticeKind.subscriptionActivated,
        );
      },
    );

    test(
      'does NOT call completePurchase when backend verification fails (e.g. 503/409)',
      () async {
        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        final client = _FakeStoreIapClient();
        final repo = _FakeIapRepository()
          ..nextError = const NetworkFailure(
            'Service unavailable',
            statusCode: 503,
          );
        addTearDown(client.dispose);

        final container = ProviderContainer(
          overrides: [
            authCtrlProvider.overrideWith(
              () => _SignedInAuthCtrl(
                const UserProfile(id: '42', email: 'a@b.com', name: 'Test'),
              ),
            ),
            storeIapClientProvider.overrideWithValue(client),
            iapRepositoryProvider.overrideWithValue(repo),
          ],
        );
        addTearDown(container.dispose);

        await container.read(authCtrlProvider.future);
        await container.read(storeIapCtrlProvider.notifier).ensureStarted();

        client.emit([
          _purchase(
            productId: 'enjoy_credits_standard',
            status: PurchaseStatus.purchased,
          ),
        ]);
        await Future<void>.delayed(Duration.zero);
        await Future<void>.delayed(Duration.zero);

        expect(repo.playCalls, 1);
        expect(repo.lastKind, 'consumable');
        expect(client.completeCalls, 0);
        expect(
          container.read(storeIapCtrlProvider).notice?.kind,
          StoreIapNoticeKind.error,
        );
      },
    );

    test(
      'ignores pending, canceled, error, and empty productID emissions',
      () async {
        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        final client = _FakeStoreIapClient();
        final repo = _FakeIapRepository();
        addTearDown(client.dispose);

        final container = ProviderContainer(
          overrides: [
            authCtrlProvider.overrideWith(
              () => _SignedInAuthCtrl(
                const UserProfile(id: '42', email: 'a@b.com', name: 'Test'),
              ),
            ),
            storeIapClientProvider.overrideWithValue(client),
            iapRepositoryProvider.overrideWithValue(repo),
          ],
        );
        addTearDown(container.dispose);

        await container.read(authCtrlProvider.future);
        await container.read(storeIapCtrlProvider.notifier).ensureStarted();

        client.emit([
          _purchase(productId: '', status: PurchaseStatus.purchased),
          _purchase(
            productId: 'enjoy_pro_yearly',
            status: PurchaseStatus.pending,
          ),
          _purchase(
            productId: 'enjoy_pro_yearly',
            status: PurchaseStatus.canceled,
          ),
        ]);
        await Future<void>.delayed(Duration.zero);

        expect(repo.playCalls, 0);
        expect(client.completeCalls, 0);
      },
    );
  });
}
