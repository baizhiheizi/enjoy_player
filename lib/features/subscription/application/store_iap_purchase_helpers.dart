/// Pure helpers deriving store purchase keys, bound account tokens, and
/// Play replacement modes from purchase details and product ids.
library;

import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:in_app_purchase_storekit/in_app_purchase_storekit.dart';

import 'package:enjoy_player/features/subscription/domain/subscription_tier.dart';
import 'package:enjoy_player/features/subscription/domain/iap_catalog.dart';

ReplacementMode replacementModeForSwitch({
  required String oldProductId,
  required String newProductId,
}) {
  final oldSku = iapSubscriptionSkuById(oldProductId);
  final newSku = iapSubscriptionSkuById(newProductId);
  if (oldSku?.tier == SubscriptionTier.pro &&
      newSku?.tier == SubscriptionTier.lite) {
    return ReplacementMode.deferred;
  }
  return ReplacementMode.withTimeProration;
}

String iapPurchaseKey(PurchaseDetails purchase) =>
    '${purchase.productID}:${purchase.purchaseID ?? purchase.verificationData.serverVerificationData}';

String? iapTransactionAccountToken(PurchaseDetails purchase) {
  if (purchase is SK2PurchaseDetails) {
    return purchase.appAccountToken?.trim();
  }
  if (purchase is GooglePlayPurchaseDetails) {
    return purchase.billingClientPurchase.obfuscatedAccountId?.trim();
  }
  return null;
}
