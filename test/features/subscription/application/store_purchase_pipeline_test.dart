import 'dart:async';
import 'package:enjoy_player/features/auth/application/account_session_provider.dart';

import 'package:enjoy_player/data/api/api_client.dart';
import 'package:enjoy_player/data/api/services/iap_api.dart';
import 'package:enjoy_player/features/subscription/domain/subscription_tier.dart';
import 'package:enjoy_player/features/subscription/application/store_purchase_pipeline.dart';
import 'package:enjoy_player/features/subscription/data/iap_repository.dart';
import 'package:enjoy_player/features/subscription/data/store_iap_client.dart';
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

const _tokenA = '11111111-1111-4111-8111-111111111111';
const _tokenB = '22222222-2222-4222-8222-222222222222';

class _StubStoreClient implements StoreIapClient {
  int completeCalls = 0;

  @override
  Stream<List<PurchaseDetails>> get purchaseStream =>
      const Stream<List<PurchaseDetails>>.empty();

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<ProductDetailsResponse> queryProductDetails(
    Set<String> identifiers,
  ) async => ProductDetailsResponse(
    productDetails: const <ProductDetails>[],
    notFoundIDs: const <String>[],
  );

  @override
  Future<bool> buySubscription({
    required ProductDetails productDetails,
    required String applicationUserName,
    GooglePlayPurchaseDetails? oldSubscription,
    ReplacementMode? replacementMode,
  }) async => true;

  @override
  Future<bool> buyConsumable({
    required ProductDetails productDetails,
    required String applicationUserName,
  }) async => true;

  @override
  Future<void> completePurchase(PurchaseDetails purchase) async {
    completeCalls++;
  }

  @override
  Future<void> restorePurchases({String? applicationUserName}) async {}

  @override
  Future<GooglePlayPurchaseDetails?> findActiveGooglePlaySubscription({
    String? applicationUserName,
  }) async => null;
}

class _StubIapRepository extends IapRepository {
  _StubIapRepository()
    : super(
        IapApi(
          ApiClient(
            httpClient: http.Client(),
            getBaseUrl: () async => 'https://enjoy.bot',
            getAccessToken: () async => null,
          ),
        ),
      );

  int appleCalls = 0;
  int playCalls = 0;
  Completer<IapVerifyResult>? gate;
  Object? error;
  IapVerifyResult nextResult = const IapVerifyResult(
    kind: 'subscription',
    productId: 'enjoy_pro_yearly',
    transactionId: 'tx-1',
  );

  @override
  Future<IapVerifyResult> verifyApple({
    String? signedTransaction,
    String? transactionId,
    String? productId,
  }) async {
    appleCalls++;
    if (gate != null) return gate!.future;
    if (error != null) throw error!;
    return nextResult;
  }

  @override
  Future<IapVerifyResult> verifyGooglePlay({
    required String productId,
    required String purchaseToken,
    String? kind,
  }) async {
    playCalls++;
    if (gate != null) return gate!.future;
    if (error != null) throw error!;
    return nextResult;
  }
}

SK2PurchaseDetails _sk2Purchase({
  String productId = 'enjoy_pro_yearly',
  String purchaseId = 'sk2-1',
  String? appAccountToken,
  bool pendingComplete = true,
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
    status: PurchaseStatus.purchased,
    appAccountToken: appAccountToken,
  )..pendingCompletePurchase = pendingComplete;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
  });

  group('StorePurchasePipeline', () {
    test(
      'onAccountChanged cancels in-flight token resolution, clears cache, and blocks stale warmAccountToken',
      () async {
        const mounted = true;
        String? userId = 'u1';
        final statusGate = Completer<SubscriptionStatus>();
        final repo = _StubIapRepository();
        final storeClient = _StubStoreClient();

        var session = AccountSession('u1');
        final pipeline = StorePurchasePipeline(
          session: session,
          isMounted: () => mounted,
          readUserId: () async => userId,
          readStatusFuture: () => statusGate.future,
          readIapRepository: () => repo,
          readStoreClient: () => storeClient,
        );

        final inFlight = pipeline.requireAccountToken();
        await Future<void>.delayed(Duration.zero);

        userId = 'u2';
        pipeline.onAccountChanged(session = session.transition(userId));

        await expectLater(
          inFlight,
          throwsA(
            isA<StateError>().having(
              (e) => e.message,
              'message',
              'iap_account_token_unavailable',
            ),
          ),
        );

        pipeline.warmAccountToken(
          userId: 'u2',
          statusAsync: const AsyncData(
            SubscriptionStatus(
              subscriptionActive: false,
              subscriptionTier: SubscriptionTier.free,
              iapAccountToken: _tokenA,
            ),
          ),
        );

        statusGate.complete(
          const SubscriptionStatus(
            subscriptionActive: false,
            subscriptionTier: SubscriptionTier.free,
            iapAccountToken: _tokenB,
          ),
        );

        expect(await pipeline.requireAccountToken(), _tokenB);
      },
    );

    test(
      'warmAccountToken seeds the initial pipeline session after sign-in',
      () async {
        var statusCalls = 0;
        final session = AccountSession(null).transition('u1');
        final pipeline = StorePurchasePipeline(
          session: session,
          isMounted: () => true,
          readUserId: () async => 'u1',
          readStatusFuture: () async {
            statusCalls++;
            return const SubscriptionStatus(
              subscriptionActive: false,
              subscriptionTier: SubscriptionTier.free,
              iapAccountToken: _tokenB,
            );
          },
          readIapRepository: _StubIapRepository.new,
          readStoreClient: _StubStoreClient.new,
        );

        pipeline.warmAccountToken(
          userId: 'u1',
          statusAsync: const AsyncLoading<SubscriptionStatus>(),
        );
        pipeline.warmAccountToken(
          userId: 'u1',
          statusAsync: const AsyncData(
            SubscriptionStatus(
              subscriptionActive: false,
              subscriptionTier: SubscriptionTier.free,
              iapAccountToken: _tokenA,
            ),
          ),
        );

        expect(await pipeline.requireAccountToken(), _tokenA);
        expect(statusCalls, 0);
      },
    );

    test(
      'defers signed-out and owner-mismatched purchases and replays serialized single-pass-at-a-time',
      () async {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        String? userId;
        var currentToken = _tokenA;
        final repo = _StubIapRepository();
        final storeClient = _StubStoreClient();

        var session = AccountSession('u1');
        final pipeline = StorePurchasePipeline(
          session: session,
          isMounted: () => true,
          readUserId: () async => userId,
          readStatusFuture: () async => SubscriptionStatus(
            subscriptionActive: false,
            subscriptionTier: SubscriptionTier.free,
            iapAccountToken: currentToken,
          ),
          readIapRepository: () => repo,
          readStoreClient: () => storeClient,
        );

        final purchaseA = _sk2Purchase(
          purchaseId: 'tx-a',
          appAccountToken: _tokenA,
        );

        expect(
          await pipeline.verifyPurchase(purchaseA),
          isA<StorePurchaseDeferred>(),
        );
        expect(pipeline.hasDeferred, isTrue);

        userId = 'u2';
        currentToken = _tokenB;
        pipeline.onAccountChanged(session = session.transition(userId));
        expect(
          await pipeline.verifyPurchase(purchaseA),
          isA<StorePurchaseOwnerMismatchDeferred>(),
        );
        expect(pipeline.hasDeferred, isTrue);
        expect(repo.appleCalls, 0);

        final firstPassGate = Completer<void>();
        var replayPasses = 0;
        final firstReplay = pipeline.replayDeferred((purchases) async {
          replayPasses++;
          if (replayPasses == 1) {
            userId = 'u1';
            currentToken = _tokenA;
            pipeline.onAccountChanged(session = session.transition(userId));
            unawaited(pipeline.replayDeferred((_) async {}));
            await firstPassGate.future;
            return;
          }
          for (final p in purchases) {
            final outcome = await pipeline.verifyPurchase(p);
            expect(outcome, isA<StorePurchaseVerified>());
          }
        });

        await Future<void>.delayed(Duration.zero);
        expect(replayPasses, 1);
        firstPassGate.complete();
        await firstReplay;

        expect(replayPasses, 2);
        expect(pipeline.hasDeferred, isFalse);
        expect(repo.appleCalls, 1);
        expect(storeClient.completeCalls, 1);
      },
    );

    test(
      'dedupes concurrent verifyPurchase calls by purchase key and releases key afterward',
      () async {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        final verifyGate = Completer<IapVerifyResult>();
        final repo = _StubIapRepository()..gate = verifyGate;
        final storeClient = _StubStoreClient();

        final session = AccountSession('u1');
        final pipeline = StorePurchasePipeline(
          session: session,
          isMounted: () => true,
          readUserId: () async => 'u1',
          readStatusFuture: () async => const SubscriptionStatus(
            subscriptionActive: false,
            subscriptionTier: SubscriptionTier.free,
            iapAccountToken: _tokenA,
          ),
          readIapRepository: () => repo,
          readStoreClient: () => storeClient,
        );

        final purchase = _sk2Purchase(
          purchaseId: 'tx-dedupe',
          appAccountToken: _tokenA,
        );

        final first = pipeline.verifyPurchase(purchase);
        await Future<void>.delayed(Duration.zero);
        expect(pipeline.isVerifyingEmpty, isFalse);

        final duplicate = await pipeline.verifyPurchase(purchase);
        expect(duplicate, isA<StorePurchaseDuplicateSkipped>());
        expect(repo.appleCalls, 1);

        verifyGate.complete(
          const IapVerifyResult(
            kind: 'subscription',
            productId: 'enjoy_pro_yearly',
            transactionId: 'tx-dedupe',
          ),
        );

        final firstOutcome = await first;
        expect(firstOutcome, isA<StorePurchaseVerified>());
        expect(pipeline.isVerifyingEmpty, isTrue);

        repo.gate = null;
        final replayAfterFinish = await pipeline.verifyPurchase(purchase);
        expect(replayAfterFinish, isA<StorePurchaseVerified>());
        expect(repo.appleCalls, 2);
      },
    );

    test(
      'returns StorePurchaseUserChanged after completing purchase when user switches mid-verify',
      () async {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        String? userId = 'u1';
        final verifyGate = Completer<IapVerifyResult>();
        final repo = _StubIapRepository()..gate = verifyGate;
        final storeClient = _StubStoreClient();

        var session = AccountSession('u1');
        final pipeline = StorePurchasePipeline(
          session: session,
          isMounted: () => true,
          readUserId: () async => userId,
          readStatusFuture: () async => const SubscriptionStatus(
            subscriptionActive: false,
            subscriptionTier: SubscriptionTier.free,
            iapAccountToken: _tokenA,
          ),
          readIapRepository: () => repo,
          readStoreClient: () => storeClient,
        );

        final future = pipeline.verifyPurchase(
          _sk2Purchase(purchaseId: 'tx-switch', appAccountToken: _tokenA),
        );
        await Future<void>.delayed(Duration.zero);

        userId = 'u2';
        pipeline.onAccountChanged(session = session.transition(userId));
        verifyGate.complete(
          const IapVerifyResult(
            kind: 'subscription',
            productId: 'enjoy_pro_yearly',
            transactionId: 'tx-switch',
          ),
        );

        expect(await future, isA<StorePurchaseUserChanged>());
        expect(storeClient.completeCalls, 1);
      },
    );
  });
}
