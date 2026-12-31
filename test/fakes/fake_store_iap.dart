import 'dart:async';

import 'package:enjoy_player/data/api/services/iap_api.dart';
import 'package:enjoy_player/features/subscription/data/iap_repository.dart';
import 'package:enjoy_player/features/subscription/data/store_iap_client.dart';
import 'package:enjoy_player/features/subscription/domain/iap_verify_result.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';

import '../fixtures/test_api_client.dart';

/// Broadcast-stream-backed [StoreIapClient] double for IAP controller tests.
class FakeStoreIapClient implements StoreIapClient {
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
  List<ProductDetails> productsToReturn = const <ProductDetails>[];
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
      notFoundIDs: const <String>[],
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

/// Offline [IapRepository] double with configurable results, errors, and gate.
class FakeIapRepository extends IapRepository {
  FakeIapRepository({this.nextAppleResult, this.nextPlayResult})
    : super(IapApi(createTestApiClient(baseUrl: 'https://enjoy.bot')));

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
