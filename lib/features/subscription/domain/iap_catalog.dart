/// Canonical App Store and Google Play product catalog identifiers.
library;

import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/subscription/presentation/widgets/tier_catalog_interval.dart';

class IapSubscriptionSku {
  const IapSubscriptionSku({
    required this.productId,
    required this.tier,
    required this.interval,
  });

  final String productId;
  final SubscriptionTier tier;
  final CatalogInterval interval;
}

class IapConsumableSku {
  const IapConsumableSku({
    required this.productId,
    required this.packageId,
    required this.credits,
    this.bonusPercent,
    this.recommended = false,
  });

  final String productId;
  final String packageId;
  final int credits;
  final int? bonusPercent;
  final bool recommended;
}

const List<IapSubscriptionSku> kIapSubscriptionSkus = [
  IapSubscriptionSku(
    productId: 'enjoy_lite_monthly',
    tier: SubscriptionTier.lite,
    interval: CatalogInterval.month,
  ),
  IapSubscriptionSku(
    productId: 'enjoy_lite_yearly',
    tier: SubscriptionTier.lite,
    interval: CatalogInterval.year,
  ),
  IapSubscriptionSku(
    productId: 'enjoy_pro_monthly',
    tier: SubscriptionTier.pro,
    interval: CatalogInterval.month,
  ),
  IapSubscriptionSku(
    productId: 'enjoy_pro_yearly',
    tier: SubscriptionTier.pro,
    interval: CatalogInterval.year,
  ),
];

const List<IapConsumableSku> kIapConsumableSkus = [
  IapConsumableSku(
    productId: 'enjoy_credits_starter',
    packageId: 'credits_starter',
    credits: 550000,
  ),
  IapConsumableSku(
    productId: 'enjoy_credits_standard',
    packageId: 'credits_standard',
    credits: 1700000,
    bonusPercent: 8,
    recommended: true,
  ),
  IapConsumableSku(
    productId: 'enjoy_credits_pro',
    packageId: 'credits_pro',
    credits: 6000000,
    bonusPercent: 16,
  ),
];

final Set<String> kIapAllProductIds = {
  for (final sku in kIapSubscriptionSkus) sku.productId,
  for (final sku in kIapConsumableSkus) sku.productId,
};

String? iapProductIdForPlan(SubscriptionTier tier, CatalogInterval interval) {
  for (final sku in kIapSubscriptionSkus) {
    if (sku.tier == tier && sku.interval == interval) {
      return sku.productId;
    }
  }
  return null;
}

IapSubscriptionSku? iapSubscriptionSkuById(String productId) {
  for (final sku in kIapSubscriptionSkus) {
    if (sku.productId == productId) return sku;
  }
  return null;
}

IapConsumableSku? iapConsumableSkuById(String productId) {
  for (final sku in kIapConsumableSkus) {
    if (sku.productId == productId) return sku;
  }
  return null;
}

bool isIapConsumableProductId(String productId) =>
    iapConsumableSkuById(productId) != null;

bool isIapSubscriptionProductId(String productId) =>
    iapSubscriptionSkuById(productId) != null;

String iapKindForProductId(String productId) =>
    isIapConsumableProductId(productId) ? 'consumable' : 'subscription';
