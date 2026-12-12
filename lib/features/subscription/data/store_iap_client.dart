/// StoreKit 2 and Google Play Billing SDK boundary for native in-app purchases.
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:in_app_purchase_storekit/in_app_purchase_storekit.dart';

import 'package:enjoy_player/core/platform/subscription_purchase_capability.dart';
import 'package:enjoy_player/features/subscription/domain/iap_catalog.dart';

abstract interface class StoreIapClient {
  Stream<List<PurchaseDetails>> get purchaseStream;

  Future<bool> isAvailable();

  Future<ProductDetailsResponse> queryProductDetails(Set<String> identifiers);

  Future<bool> buySubscription({
    required ProductDetails productDetails,
    required String applicationUserName,
    GooglePlayPurchaseDetails? oldSubscription,
    ReplacementMode? replacementMode,
  });

  Future<bool> buyConsumable({
    required ProductDetails productDetails,
    required String applicationUserName,
  });

  Future<void> completePurchase(PurchaseDetails purchase);

  Future<void> restorePurchases({String? applicationUserName});

  Future<GooglePlayPurchaseDetails?> findActiveGooglePlaySubscription({
    String? applicationUserName,
  });
}

class FlutterStoreIapClient implements StoreIapClient {
  bool get _supportsNativeStore =>
      resolvePurchaseChannel() == PurchaseChannel.storeIap &&
      (Platform.isIOS || Platform.isAndroid || Platform.isMacOS);

  @override
  Stream<List<PurchaseDetails>> get purchaseStream {
    if (!_supportsNativeStore) return const Stream.empty();
    return InAppPurchase.instance.purchaseStream;
  }

  @override
  Future<bool> isAvailable() async {
    if (!_supportsNativeStore) return false;
    try {
      return await InAppPurchase.instance.isAvailable();
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<ProductDetailsResponse> queryProductDetails(
    Set<String> identifiers,
  ) async {
    if (!_supportsNativeStore) {
      return ProductDetailsResponse(
        productDetails: const [],
        notFoundIDs: identifiers.toList(),
      );
    }
    return InAppPurchase.instance.queryProductDetails(identifiers);
  }

  @override
  Future<bool> buySubscription({
    required ProductDetails productDetails,
    required String applicationUserName,
    GooglePlayPurchaseDetails? oldSubscription,
    ReplacementMode? replacementMode,
  }) async {
    if (!_supportsNativeStore) return false;
    if (Platform.isAndroid) {
      final offerToken = productDetails is GooglePlayProductDetails
          ? productDetails.offerToken
          : null;
      final changeParam = oldSubscription != null
          ? ChangeSubscriptionParam(
              oldPurchaseDetails: oldSubscription,
              replacementMode:
                  replacementMode ?? ReplacementMode.withTimeProration,
            )
          : null;
      final param = GooglePlayPurchaseParam(
        productDetails: productDetails,
        applicationUserName: applicationUserName,
        offerToken: offerToken,
        changeSubscriptionParam: changeParam,
      );
      return InAppPurchase.instance.buyNonConsumable(purchaseParam: param);
    }
    final param = Sk2PurchaseParam(
      productDetails: productDetails,
      applicationUserName: applicationUserName,
    );
    return InAppPurchase.instance.buyNonConsumable(purchaseParam: param);
  }

  @override
  Future<bool> buyConsumable({
    required ProductDetails productDetails,
    required String applicationUserName,
  }) async {
    if (!_supportsNativeStore) return false;
    if (Platform.isAndroid) {
      final param = GooglePlayPurchaseParam(
        productDetails: productDetails,
        applicationUserName: applicationUserName,
      );
      return InAppPurchase.instance.buyConsumable(
        purchaseParam: param,
        autoConsume: false,
      );
    }
    final param = Sk2PurchaseParam(
      productDetails: productDetails,
      applicationUserName: applicationUserName,
    );
    return InAppPurchase.instance.buyConsumable(
      purchaseParam: param,
      autoConsume: true,
    );
  }

  @override
  Future<void> completePurchase(PurchaseDetails purchase) async {
    if (!_supportsNativeStore) return;
    await InAppPurchase.instance.completePurchase(purchase);
  }

  @override
  Future<void> restorePurchases({String? applicationUserName}) async {
    if (!_supportsNativeStore) return;
    await InAppPurchase.instance.restorePurchases(
      applicationUserName: applicationUserName,
    );
  }

  @override
  Future<GooglePlayPurchaseDetails?> findActiveGooglePlaySubscription({
    String? applicationUserName,
  }) async {
    if (!_supportsNativeStore || !Platform.isAndroid) return null;
    final expected = applicationUserName?.trim();
    if (expected == null || expected.isEmpty) return null;
    final addition = InAppPurchase.instance
        .getPlatformAddition<InAppPurchaseAndroidPlatformAddition>();
    final response = await addition.queryPastPurchases(
      applicationUserName: expected,
    );
    return selectActiveGooglePlaySubscription(response.pastPurchases, expected);
  }
}

/// Selects the active Play subscription owned by [applicationUserName].
GooglePlayPurchaseDetails? selectActiveGooglePlaySubscription(
  Iterable<GooglePlayPurchaseDetails> pastPurchases,
  String? applicationUserName,
) {
  final expected = applicationUserName?.trim();
  if (expected == null || expected.isEmpty) return null;
  for (final purchase in pastPurchases) {
    final accountId = purchase.billingClientPurchase.obfuscatedAccountId
        ?.trim();
    if (isIapSubscriptionProductId(purchase.productID) &&
        purchase.billingClientPurchase.purchaseState ==
            PurchaseStateWrapper.purchased &&
        accountId != null &&
        accountId.isNotEmpty &&
        accountId.toLowerCase() == expected.toLowerCase()) {
      return purchase;
    }
  }
  return null;
}
