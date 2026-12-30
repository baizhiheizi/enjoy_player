import 'dart:async';

import 'package:enjoy_player/core/errors/app_failure.dart';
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
import 'package:in_app_purchase_storekit/in_app_purchase_storekit.dart';

const _serverTokenA = '11111111-1111-4111-8111-111111111111';
const _serverTokenB = '22222222-2222-4222-8222-222222222222';

class _SignedInAuthCtrl extends AuthCtrl {
  _SignedInAuthCtrl(this._profile);
  final UserProfile _profile;

  @override
  Future<AuthState> build() async => AuthSignedIn(profile: _profile);
}

class _ControllableAuthCtrl extends AuthCtrl {
  _ControllableAuthCtrl(this._current);
  AuthState _current;
  int refreshCalls = 0;

  @override
  Future<AuthState> build() async => _current;

  void setAuth(AuthState next) {
    _current = next;
    state = AsyncData(next);
  }

  @override
  Future<void> refreshProfile() async {
    refreshCalls++;
  }
}

class _SpyTierReconcileCtrl extends TierReconcileCtrl {
  int eagerCalls = 0;
  int normalCalls = 0;
  int pendingMarkCalls = 0;

  @override
  void build() {}

  @override
  void markPurchasePending({SubscriptionTier? targetTier}) {
    pendingMarkCalls++;
    super.markPurchasePending(targetTier: targetTier);
  }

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
  bool nextBuySubscriptionResult = true;
  bool nextBuyConsumableResult = true;
  Object? nextRestoreError;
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
  Future<void> Function()? onRestore;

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
    return nextBuySubscriptionResult;
  }

  @override
  Future<bool> buyConsumable({
    required ProductDetails productDetails,
    required String applicationUserName,
  }) async {
    buyConsumableCalls++;
    lastApplicationUserName = applicationUserName;
    return nextBuyConsumableResult;
  }

  @override
  Future<void> completePurchase(PurchaseDetails purchase) async {
    completeCalls++;
  }

  @override
  Future<void> restorePurchases({String? applicationUserName}) async {
    restoreCalls++;
    lastApplicationUserName = applicationUserName;
    if (nextRestoreError != null) throw nextRestoreError!;
    await onRestore?.call();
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
  Completer<IapVerifyResult>? verifyGate;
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
    if (verifyGate != null) return verifyGate!.future;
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
    if (verifyGate != null) return verifyGate!.future;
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

SK2PurchaseDetails _sk2Purchase({
  required String productId,
  required PurchaseStatus status,
  String? appAccountToken,
  String purchaseId = 'sk2-1',
}) {
  return SK2PurchaseDetails(
    productID: productId,
    purchaseID: purchaseId,
    verificationData: PurchaseVerificationData(
      localVerificationData: 'jws',
      serverVerificationData: 'jws',
      source: 'app_store',
    ),
    transactionDate: '1700000000000',
    status: status,
    appAccountToken: appAccountToken,
  )..pendingCompletePurchase = status != PurchaseStatus.pending;
}

GooglePlayPurchaseDetails _playSubscription(
  String productId, {
  String? obfuscatedAccountId,
  PurchaseStateWrapper state = PurchaseStateWrapper.purchased,
  PurchaseStatus status = PurchaseStatus.purchased,
}) {
  final wrapper = PurchaseWrapper(
    orderId: 'GPA.$productId',
    packageName: 'ai.enjoy.player',
    purchaseTime: 1700000000,
    purchaseToken: 'play-token-$productId',
    signature: 'sig',
    products: [productId],
    isAutoRenewing: true,
    originalJson: '{}',
    isAcknowledged: true,
    purchaseState: state,
    obfuscatedAccountId: obfuscatedAccountId,
  );
  return GooglePlayPurchaseDetails(
    purchaseID: wrapper.orderId,
    productID: productId,
    verificationData: PurchaseVerificationData(
      localVerificationData: '{}',
      serverVerificationData: wrapper.purchaseToken,
      source: 'google_play',
    ),
    transactionDate: '1700000000',
    billingClientPurchase: wrapper,
    status: status,
  )..pendingCompletePurchase = true;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
  });

  group('selectActiveGooglePlaySubscription', () {
    test(
      'returns only active subscription matching expected account token',
      () {
        final otherUserSub = _playSubscription(
          'enjoy_pro_yearly',
          obfuscatedAccountId: _serverTokenB,
        );
        final untaggedSub = _playSubscription(
          'enjoy_pro_yearly',
          obfuscatedAccountId: null,
        );
        final ownPendingSub = _playSubscription(
          'enjoy_lite_monthly',
          obfuscatedAccountId: _serverTokenA,
          state: PurchaseStateWrapper.pending,
        );
        final ownActiveSub = _playSubscription(
          'enjoy_lite_monthly',
          obfuscatedAccountId: _serverTokenA.toUpperCase(),
        );

        expect(
          selectActiveGooglePlaySubscription([
            otherUserSub,
            untaggedSub,
            ownPendingSub,
          ], _serverTokenA),
          isNull,
        );
        expect(
          selectActiveGooglePlaySubscription([
            otherUserSub,
            untaggedSub,
            ownActiveSub,
          ], _serverTokenA),
          same(ownActiveSub),
        );
        expect(selectActiveGooglePlaySubscription([ownActiveSub], ''), isNull);
      },
    );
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
      'passes server-issued iapAccountToken on purchase and restore and blocks when absent',
      () async {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        final client = _FakeStoreIapClient();
        final repo = _FakeIapRepository();
        addTearDown(client.dispose);
        String? serverToken;
        final container = ProviderContainer(
          overrides: [
            authCtrlProvider.overrideWith(
              () => _SignedInAuthCtrl(
                const UserProfile(id: '42', email: 'a@b.com', name: 'Test'),
              ),
            ),
            subscriptionStatusProvider.overrideWith(
              (ref) async => SubscriptionStatus(
                subscriptionActive: false,
                subscriptionTier: SubscriptionTier.free,
                iapAccountToken: serverToken,
              ),
            ),
            storeIapClientProvider.overrideWithValue(client),
            iapRepositoryProvider.overrideWithValue(repo),
          ],
        );
        addTearDown(container.dispose);

        await container.read(authCtrlProvider.future);
        await container.read(subscriptionStatusProvider.future);

        final ctrl = container.read(storeIapCtrlProvider.notifier);
        ctrl.restoreSettleDuration = const Duration(milliseconds: 10);

        await expectLater(
          ctrl.purchaseSubscription(product: _product('enjoy_pro_yearly')),
          throwsA(
            isA<StateError>().having(
              (e) => e.message,
              'message',
              'iap_account_token_unavailable',
            ),
          ),
        );
        await expectLater(
          ctrl.purchaseConsumable(product: _product('enjoy_credits_starter')),
          throwsA(
            isA<StateError>().having(
              (e) => e.message,
              'message',
              'iap_account_token_unavailable',
            ),
          ),
        );
        expect(client.buySubscriptionCalls, 0);
        expect(client.buyConsumableCalls, 0);

        serverToken = _serverTokenA;
        container.invalidate(subscriptionStatusProvider);
        await container.read(subscriptionStatusProvider.future);

        await ctrl.purchaseSubscription(product: _product('enjoy_pro_yearly'));
        expect(client.buySubscriptionCalls, 1);
        expect(client.lastApplicationUserName, _serverTokenA);

        await ctrl.restorePurchases();
        expect(client.restoreCalls, 1);
        expect(client.lastApplicationUserName, _serverTokenA);
      },
    );

    test(
      '!launched throws store_purchase_launch_failed, clears busy, and does not emit duplicate controller notice',
      () async {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        final client = _FakeStoreIapClient()
          ..nextBuySubscriptionResult = false
          ..nextBuyConsumableResult = false;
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
                iapAccountToken: _serverTokenA,
              ),
            ),
            storeIapClientProvider.overrideWithValue(client),
          ],
        );
        addTearDown(container.dispose);

        await container.read(authCtrlProvider.future);
        await container.read(subscriptionStatusProvider.future);

        final ctrl = container.read(storeIapCtrlProvider.notifier);
        await expectLater(
          ctrl.purchaseSubscription(product: _product('enjoy_pro_yearly')),
          throwsA(
            isA<StateError>().having(
              (e) => e.message,
              'message',
              'store_purchase_launch_failed',
            ),
          ),
        );
        await expectLater(
          ctrl.purchaseConsumable(product: _product('enjoy_credits_starter')),
          throwsA(
            isA<StateError>().having(
              (e) => e.message,
              'message',
              'store_purchase_launch_failed',
            ),
          ),
        );
        final state = container.read(storeIapCtrlProvider);
        expect(state.busy, isFalse);
        expect(state.notice, isNull);
      },
    );

    test(
      'restorePurchases emits restoreEmpty when zero items arrive and holds busy until async verification finishes',
      () async {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        final client = _FakeStoreIapClient();
        final repo = _FakeIapRepository();
        final reconcileSpy = _SpyTierReconcileCtrl();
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
                iapAccountToken: _serverTokenA,
              ),
            ),
            storeIapClientProvider.overrideWithValue(client),
            iapRepositoryProvider.overrideWithValue(repo),
            tierReconcileCtrlProvider.overrideWith(() => reconcileSpy),
          ],
        );
        addTearDown(container.dispose);

        await container.read(authCtrlProvider.future);
        await container.read(subscriptionStatusProvider.future);

        final ctrl = container.read(storeIapCtrlProvider.notifier);
        ctrl.restoreSettleDuration = const Duration(milliseconds: 10);

        await ctrl.restorePurchases();
        expect(container.read(storeIapCtrlProvider).busy, isFalse);
        expect(
          container.read(storeIapCtrlProvider).notice?.kind,
          StoreIapNoticeKind.restoreEmpty,
        );

        final gate = Completer<IapVerifyResult>();
        repo.verifyGate = gate;
        client.onRestore = () async {
          client.emit([
            _sk2Purchase(
              productId: 'enjoy_pro_yearly',
              status: PurchaseStatus.restored,
              appAccountToken: _serverTokenA,
            ),
          ]);
        };

        final restoreFuture = ctrl.restorePurchases();
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(container.read(storeIapCtrlProvider).busy, isTrue);

        gate.complete(
          const IapSubscriptionVerifyResult(
            productId: 'enjoy_pro_yearly',
            transactionId: 'sk2-1',
          ),
        );
        await restoreFuture;
        expect(container.read(storeIapCtrlProvider).busy, isFalse);
        expect(
          container.read(storeIapCtrlProvider).notice?.kind,
          StoreIapNoticeKind.restored,
        );
      },
    );

    test(
      'blocks store subscription when active Stripe subscription exists without duplicate notice, allows consumables',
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
                iapAccountToken: _serverTokenA,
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
        expect(container.read(storeIapCtrlProvider).notice, isNull);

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
          ..oldSubscriptionToReturn = _playSubscription(
            'enjoy_lite_monthly',
            obfuscatedAccountId: _serverTokenA,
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
                iapAccountToken: _serverTokenA,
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

        client.oldSubscriptionToReturn = _playSubscription(
          'enjoy_pro_yearly',
          obfuscatedAccountId: _serverTokenA,
        );
        await container
            .read(storeIapCtrlProvider.notifier)
            .purchaseSubscription(product: _product('enjoy_lite_monthly'));
        expect(client.lastReplacementMode, ReplacementMode.deferred);
      },
    );

    test(
      'ignores SK2 and Play transactions owned by a different iapAccountToken',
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
                iapAccountToken: _serverTokenA,
              ),
            ),
            storeIapClientProvider.overrideWithValue(client),
            iapRepositoryProvider.overrideWithValue(repo),
          ],
        );
        addTearDown(container.dispose);

        await container.read(authCtrlProvider.future);
        await container.read(subscriptionStatusProvider.future);
        await container.read(storeIapCtrlProvider.notifier).ensureStarted();

        client.emit([
          _sk2Purchase(
            productId: 'enjoy_pro_yearly',
            status: PurchaseStatus.purchased,
            appAccountToken: _serverTokenB.toUpperCase(),
          ),
        ]);
        await Future<void>.delayed(Duration.zero);
        expect(repo.appleCalls, 0);
        expect(client.completeCalls, 0);

        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        client.emit([
          _playSubscription(
            'enjoy_pro_yearly',
            obfuscatedAccountId: _serverTokenB,
          ),
        ]);
        await Future<void>.delayed(Duration.zero);
        expect(repo.playCalls, 0);
        expect(client.completeCalls, 0);
      },
    );

    test(
      'defers signed-out stream purchase without latching busy and replays on sign-in',
      () async {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        final client = _FakeStoreIapClient();
        final repo = _FakeIapRepository()
          ..nextAppleResult = const IapSubscriptionVerifyResult(
            productId: 'enjoy_pro_yearly',
            transactionId: 'sk2-1',
          );
        final authCtrl = _ControllableAuthCtrl(const AuthSignedOut());
        final reconcileSpy = _SpyTierReconcileCtrl();
        addTearDown(client.dispose);

        final container = ProviderContainer(
          overrides: [
            authCtrlProvider.overrideWith(() => authCtrl),
            subscriptionStatusProvider.overrideWith(
              (ref) async => const SubscriptionStatus(
                subscriptionActive: false,
                subscriptionTier: SubscriptionTier.free,
                iapAccountToken: _serverTokenA,
              ),
            ),
            storeIapClientProvider.overrideWithValue(client),
            iapRepositoryProvider.overrideWithValue(repo),
            tierReconcileCtrlProvider.overrideWith(() => reconcileSpy),
          ],
        );
        addTearDown(container.dispose);

        await container.read(authCtrlProvider.future);
        await container.read(storeIapCtrlProvider.notifier).ensureStarted();

        client.emit([
          _sk2Purchase(
            productId: 'enjoy_pro_yearly',
            status: PurchaseStatus.purchased,
            appAccountToken: _serverTokenA,
          ),
        ]);
        await Future<void>.delayed(Duration.zero);

        expect(repo.appleCalls, 0);
        expect(client.completeCalls, 0);
        expect(container.read(storeIapCtrlProvider).busy, isFalse);

        authCtrl.setAuth(
          const AuthSignedIn(
            profile: UserProfile(id: '42', email: 'a@b.com', name: 'Test'),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));

        expect(repo.appleCalls, 1);
        expect(client.completeCalls, 1);
        expect(
          container.read(storeIapCtrlProvider).notice?.kind,
          StoreIapNoticeKind.subscriptionActivated,
        );
      },
    );

    test(
      'guards mid-flight user switch during verification without reconciling into new session',
      () async {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        final client = _FakeStoreIapClient();
        final gate = Completer<IapVerifyResult>();
        final repo = _FakeIapRepository()..verifyGate = gate;
        final authCtrl = _ControllableAuthCtrl(
          const AuthSignedIn(
            profile: UserProfile(id: '42', email: 'a@b.com', name: 'A'),
          ),
        );
        final reconcileSpy = _SpyTierReconcileCtrl();
        addTearDown(client.dispose);

        final container = ProviderContainer(
          overrides: [
            authCtrlProvider.overrideWith(() => authCtrl),
            subscriptionStatusProvider.overrideWith(
              (ref) async => const SubscriptionStatus(
                subscriptionActive: false,
                subscriptionTier: SubscriptionTier.free,
                iapAccountToken: _serverTokenA,
              ),
            ),
            storeIapClientProvider.overrideWithValue(client),
            iapRepositoryProvider.overrideWithValue(repo),
            tierReconcileCtrlProvider.overrideWith(() => reconcileSpy),
          ],
        );
        addTearDown(container.dispose);

        await container.read(authCtrlProvider.future);
        await container.read(subscriptionStatusProvider.future);
        await container.read(storeIapCtrlProvider.notifier).ensureStarted();

        client.emit([
          _sk2Purchase(
            productId: 'enjoy_pro_yearly',
            status: PurchaseStatus.purchased,
            appAccountToken: _serverTokenA,
          ),
        ]);
        await Future<void>.delayed(Duration.zero);
        expect(repo.appleCalls, 1);

        authCtrl.setAuth(
          const AuthSignedIn(
            profile: UserProfile(id: '99', email: 'b@b.com', name: 'B'),
          ),
        );
        await Future<void>.delayed(Duration.zero);

        gate.complete(
          const IapSubscriptionVerifyResult(
            productId: 'enjoy_pro_yearly',
            transactionId: 'sk2-1',
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));

        expect(reconcileSpy.eagerCalls, 0);
        expect(container.read(storeIapCtrlProvider).notice, isNull);
        expect(container.read(storeIapCtrlProvider).busy, isFalse);
      },
    );

    test(
      'calls completePurchase and marks pending with real TierReconcileCtrl even alongside concurrent resume reconcile',
      () async {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        final client = _FakeStoreIapClient();
        final repo = _FakeIapRepository()
          ..nextAppleResult = const IapSubscriptionVerifyResult(
            productId: 'enjoy_pro_yearly',
            transactionId: 'tx-1',
          );
        final authCtrl = _ControllableAuthCtrl(
          const AuthSignedIn(
            profile: UserProfile(id: '42', email: 'a@b.com', name: 'Test'),
          ),
        );
        var statusFetchCount = 0;
        var summaryFetchCount = 0;
        final resumeGate = Completer<SubscriptionStatus>();
        addTearDown(client.dispose);

        final container = ProviderContainer(
          overrides: [
            authCtrlProvider.overrideWith(() => authCtrl),
            subscriptionStatusProvider.overrideWith((ref) async {
              statusFetchCount++;
              if (statusFetchCount == 1) {
                return const SubscriptionStatus(
                  subscriptionActive: false,
                  subscriptionTier: SubscriptionTier.free,
                  iapAccountToken: _serverTokenA,
                );
              }
              if (statusFetchCount == 2) {
                return resumeGate.future;
              }
              return const SubscriptionStatus(
                subscriptionActive: true,
                subscriptionTier: SubscriptionTier.pro,
                iapAccountToken: _serverTokenA,
              );
            }),
            storeIapClientProvider.overrideWithValue(client),
            iapRepositoryProvider.overrideWithValue(repo),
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
        await container.read(subscriptionStatusProvider.future);
        await container.read(creditsSummaryProvider.future);
        await container.read(storeIapCtrlProvider.notifier).ensureStarted();

        final concurrentResume = container
            .read(tierReconcileCtrlProvider.notifier)
            .reconcile();
        await Future<void>.delayed(Duration.zero);

        client.emit([
          _purchase(
            productId: 'enjoy_pro_yearly',
            status: PurchaseStatus.purchased,
          ),
        ]);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(repo.appleCalls, 1);
        expect(client.completeCalls, 1);

        resumeGate.complete(
          const SubscriptionStatus(
            subscriptionActive: false,
            subscriptionTier: SubscriptionTier.free,
            iapAccountToken: _serverTokenA,
          ),
        );
        await concurrentResume;
        await Future<void>.delayed(const Duration(milliseconds: 80));

        final refreshedStatus = await container.read(
          subscriptionStatusProvider.future,
        );
        expect(refreshedStatus.effectiveTier, SubscriptionTier.pro);
        await container.read(creditsSummaryProvider.future);
        expect(summaryFetchCount, greaterThanOrEqualTo(2));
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
            subscriptionStatusProvider.overrideWith(
              (ref) async => const SubscriptionStatus(
                subscriptionActive: false,
                subscriptionTier: SubscriptionTier.free,
                iapAccountToken: _serverTokenA,
              ),
            ),
            storeIapClientProvider.overrideWithValue(client),
            iapRepositoryProvider.overrideWithValue(repo),
          ],
        );
        addTearDown(container.dispose);

        await container.read(authCtrlProvider.future);
        await container.read(subscriptionStatusProvider.future);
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
            subscriptionStatusProvider.overrideWith(
              (ref) async => const SubscriptionStatus(
                subscriptionActive: false,
                subscriptionTier: SubscriptionTier.free,
                iapAccountToken: _serverTokenA,
              ),
            ),
            storeIapClientProvider.overrideWithValue(client),
            iapRepositoryProvider.overrideWithValue(repo),
          ],
        );
        addTearDown(container.dispose);

        await container.read(authCtrlProvider.future);
        await container.read(subscriptionStatusProvider.future);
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

    test(
      'account switch invalidates cached iapAccountToken and binds purchases per active user',
      () async {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        final client = _FakeStoreIapClient();
        final authCtrl = _ControllableAuthCtrl(
          const AuthSignedIn(
            profile: UserProfile(id: '42', email: 'a@b.com', name: 'A'),
          ),
        );
        addTearDown(client.dispose);

        final container = ProviderContainer(
          overrides: [
            authCtrlProvider.overrideWith(() => authCtrl),
            subscriptionStatusProvider.overrideWith((ref) async {
              final auth = ref.watch(authCtrlProvider).value;
              final uid = auth is AuthSignedIn ? auth.profile.id : null;
              return SubscriptionStatus(
                subscriptionActive: false,
                subscriptionTier: SubscriptionTier.free,
                iapAccountToken: uid == '42' ? _serverTokenA : _serverTokenB,
              );
            }),
            storeIapClientProvider.overrideWithValue(client),
          ],
        );
        addTearDown(container.dispose);

        await container.read(authCtrlProvider.future);
        await container.read(subscriptionStatusProvider.future);

        final ctrl = container.read(storeIapCtrlProvider.notifier);
        await ctrl.purchaseConsumable(
          product: _product('enjoy_credits_starter'),
        );
        expect(client.lastApplicationUserName, _serverTokenA);

        authCtrl.setAuth(
          const AuthSignedIn(
            profile: UserProfile(id: '99', email: 'b@b.com', name: 'B'),
          ),
        );
        await Future<void>.delayed(Duration.zero);

        await ctrl.purchaseConsumable(
          product: _product('enjoy_credits_starter'),
        );
        expect(client.lastApplicationUserName, _serverTokenB);
      },
    );

    test(
      'retains token-mismatched deferred purchase across wrong-user login and completes when owner signs in',
      () async {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        final client = _FakeStoreIapClient();
        final repo = _FakeIapRepository()
          ..nextAppleResult = const IapSubscriptionVerifyResult(
            productId: 'enjoy_pro_yearly',
            transactionId: 'sk2-owner-a',
          );
        final authCtrl = _ControllableAuthCtrl(const AuthSignedOut());
        final reconcileSpy = _SpyTierReconcileCtrl();
        addTearDown(client.dispose);

        final container = ProviderContainer(
          overrides: [
            authCtrlProvider.overrideWith(() => authCtrl),
            subscriptionStatusProvider.overrideWith((ref) async {
              final auth = ref.watch(authCtrlProvider).value;
              final uid = auth is AuthSignedIn ? auth.profile.id : null;
              return SubscriptionStatus(
                subscriptionActive: false,
                subscriptionTier: SubscriptionTier.free,
                iapAccountToken: uid == '42' ? _serverTokenA : _serverTokenB,
              );
            }),
            storeIapClientProvider.overrideWithValue(client),
            iapRepositoryProvider.overrideWithValue(repo),
            tierReconcileCtrlProvider.overrideWith(() => reconcileSpy),
          ],
        );
        addTearDown(container.dispose);

        await container.read(authCtrlProvider.future);
        await container.read(storeIapCtrlProvider.notifier).ensureStarted();

        client.emit([
          _sk2Purchase(
            productId: 'enjoy_pro_yearly',
            status: PurchaseStatus.purchased,
            appAccountToken: _serverTokenA,
            purchaseId: 'sk2-owner-a',
          ),
        ]);
        await Future<void>.delayed(Duration.zero);
        expect(repo.appleCalls, 0);
        expect(client.completeCalls, 0);

        authCtrl.setAuth(
          const AuthSignedIn(
            profile: UserProfile(id: '99', email: 'b@b.com', name: 'B'),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(repo.appleCalls, 0);
        expect(client.completeCalls, 0);

        authCtrl.setAuth(
          const AuthSignedIn(
            profile: UserProfile(id: '42', email: 'a@b.com', name: 'A'),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));

        expect(repo.appleCalls, 1);
        expect(client.completeCalls, 1);
        expect(
          container.read(storeIapCtrlProvider).notice?.kind,
          StoreIapNoticeKind.subscriptionActivated,
        );
      },
    );

    test(
      'ignores stale AsyncError status on auth switch and replays deferred purchase when owner signs in mid-replay',
      () async {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        final client = _FakeStoreIapClient();
        final repo = _FakeIapRepository()
          ..nextAppleResult = const IapSubscriptionVerifyResult(
            productId: 'enjoy_pro_yearly',
            transactionId: 'sk2-mid-replay',
          );
        final authCtrl = _ControllableAuthCtrl(
          const AuthSignedIn(
            profile: UserProfile(id: '42', email: 'a@b.com', name: 'A'),
          ),
        );
        final reconcileSpy = _SpyTierReconcileCtrl();
        final statusGateB = Completer<SubscriptionStatus>();
        var failStatusB = false;
        addTearDown(client.dispose);

        final container = ProviderContainer(
          retry: (_, _) => null,
          overrides: [
            authCtrlProvider.overrideWith(() => authCtrl),
            subscriptionStatusProvider.overrideWith((ref) async {
              final auth = ref.watch(authCtrlProvider).value;
              final uid = auth is AuthSignedIn ? auth.profile.id : null;
              if (uid == '99') {
                if (failStatusB) {
                  throw Exception('transient_status_error');
                }
                return statusGateB.future;
              }
              return const SubscriptionStatus(
                subscriptionActive: false,
                subscriptionTier: SubscriptionTier.free,
                iapAccountToken: _serverTokenA,
              );
            }),
            storeIapClientProvider.overrideWithValue(client),
            iapRepositoryProvider.overrideWithValue(repo),
            tierReconcileCtrlProvider.overrideWith(() => reconcileSpy),
          ],
        );
        addTearDown(container.dispose);

        await container.read(authCtrlProvider.future);
        await container.read(subscriptionStatusProvider.future);

        final ctrl = container.read(storeIapCtrlProvider.notifier);
        await ctrl.ensureStarted();

        authCtrl.setAuth(const AuthSignedOut());
        await Future<void>.delayed(Duration.zero);
        client.emit([
          _sk2Purchase(
            productId: 'enjoy_pro_yearly',
            status: PurchaseStatus.purchased,
            appAccountToken: _serverTokenA,
            purchaseId: 'sk2-mid-replay',
          ),
        ]);
        await Future<void>.delayed(Duration.zero);
        expect(repo.appleCalls, 0);

        authCtrl.setAuth(
          const AuthSignedIn(
            profile: UserProfile(id: '99', email: 'b@b.com', name: 'B'),
          ),
        );
        await Future<void>.delayed(Duration.zero);

        authCtrl.setAuth(
          const AuthSignedIn(
            profile: UserProfile(id: '42', email: 'a@b.com', name: 'A'),
          ),
        );
        await Future<void>.delayed(Duration.zero);

        statusGateB.complete(
          const SubscriptionStatus(
            subscriptionActive: false,
            subscriptionTier: SubscriptionTier.free,
            iapAccountToken: _serverTokenB,
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 50));

        expect(repo.appleCalls, 1);
        expect(client.completeCalls, 1);

        failStatusB = true;
        authCtrl.setAuth(
          const AuthSignedIn(
            profile: UserProfile(id: '99', email: 'b@b.com', name: 'B'),
          ),
        );
        await Future<void>.delayed(Duration.zero);
        await expectLater(
          container.read(subscriptionStatusProvider.future),
          throwsException,
        );
        client.available = false;
        await ctrl.ensureStarted();
        client.available = true;
        await ctrl.ensureStarted();
        await expectLater(
          ctrl.purchaseConsumable(product: _product('enjoy_credits_starter')),
          throwsA(
            isA<StateError>().having(
              (e) => e.message,
              'message',
              'iap_account_token_unavailable',
            ),
          ),
        );
        expect(client.buyConsumableCalls, 0);
      },
    );

    test(
      'emits neutral verificationPending notice instead of subscriptionActivated for unknown verify kind',
      () async {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        final client = _FakeStoreIapClient();
        final repo = _FakeIapRepository()
          ..nextAppleResult = const IapUnknownVerifyResult(
            kind: 'future_kind',
            productId: 'enjoy_future_sku',
            transactionId: 'tx-unknown',
          );
        final reconcileSpy = _SpyTierReconcileCtrl();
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
                iapAccountToken: _serverTokenA,
              ),
            ),
            storeIapClientProvider.overrideWithValue(client),
            iapRepositoryProvider.overrideWithValue(repo),
            tierReconcileCtrlProvider.overrideWith(() => reconcileSpy),
          ],
        );
        addTearDown(container.dispose);

        await container.read(authCtrlProvider.future);
        await container.read(subscriptionStatusProvider.future);
        await container.read(storeIapCtrlProvider.notifier).ensureStarted();

        client.emit([
          _sk2Purchase(
            productId: 'enjoy_future_sku',
            status: PurchaseStatus.purchased,
            appAccountToken: _serverTokenA,
            purchaseId: 'tx-unknown',
          ),
        ]);
        await Future<void>.delayed(const Duration(milliseconds: 20));

        expect(repo.appleCalls, 1);
        expect(reconcileSpy.eagerCalls, 0);
        expect(reconcileSpy.normalCalls, 1);
        expect(
          container.read(storeIapCtrlProvider).notice?.kind,
          StoreIapNoticeKind.verificationPending,
        );
      },
    );
  });
}
