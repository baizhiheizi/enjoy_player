/// Live subscription snapshot from `GET /api/v1/subscriptions`.
library;

import 'package:enjoy_player/features/subscription/domain/subscription_tier.dart';
import 'package:enjoy_player/features/subscription/domain/auto_renew_billing.dart';

/// The tier daily-credit table — the single source of truth for the
/// entitlement mapping. [SubscriptionStatus.dailyCreditsLimit] gates the
/// paid tiers behind [SubscriptionStatus.isPaidTier]; cold-start call sites
/// (profile credits card, lookup sheet chip) read the bare tier until the
/// live status resolves.
int dailyCreditsLimitForTier(SubscriptionTier tier) {
  switch (tier) {
    case SubscriptionTier.pro:
      return 60000;
    case SubscriptionTier.lite:
      return 20000;
    case SubscriptionTier.free:
      return 1000;
  }
}

class SubscriptionStatus {
  const SubscriptionStatus({
    required this.subscriptionActive,
    required this.subscriptionTier,
    this.subscriptionExpireDate,
    this.autoRenew,
    this.iapAccountToken,
  });

  factory SubscriptionStatus.fromJson(Map<String, dynamic> json) {
    final autoRenewRaw = json['autoRenew'];
    AutoRenewBilling? autoRenew;
    if (autoRenewRaw is Map) {
      autoRenew = AutoRenewBilling.fromJson(
        Map<String, dynamic>.from(autoRenewRaw),
      );
    }
    final rawToken = json['iapAccountToken'] as String?;
    final trimmedToken = rawToken?.trim();
    return SubscriptionStatus(
      subscriptionActive: json['subscriptionActive'] == true,
      subscriptionTier:
          subscriptionTierFromJson(json['subscriptionTier']) ??
          SubscriptionTier.free,
      subscriptionExpireDate: json['subscriptionExpireDate'] as String?,
      autoRenew: autoRenew,
      iapAccountToken: trimmedToken != null && trimmedToken.isNotEmpty
          ? trimmedToken
          : null,
    );
  }

  final bool subscriptionActive;
  final SubscriptionTier subscriptionTier;
  final String? subscriptionExpireDate;
  final AutoRenewBilling? autoRenew;
  final String? iapAccountToken;

  bool get isPro =>
      subscriptionTier == SubscriptionTier.pro && subscriptionActive;

  bool get isLite =>
      subscriptionTier == SubscriptionTier.lite && subscriptionActive;

  bool get isPaidTier => isPro || isLite;

  /// Effective tier gated on [subscriptionActive], matching backend spend gates.
  SubscriptionTier get effectiveTier =>
      isPaidTier ? subscriptionTier : SubscriptionTier.free;

  /// True when the user has a living auto-renew subscription.
  bool get hasActiveAutoRenewPlan => autoRenew?.isActivelyRenewing ?? false;

  /// True when the subscription is managed through Apple App Store or Google Play.
  bool get isStoreManaged => autoRenew?.isStoreManaged ?? false;

  /// True when an active store-managed subscription is present.
  bool get hasActiveStoreManagedPlan =>
      (autoRenew?.active ?? false) && isStoreManaged;

  int get dailyCreditsLimit => dailyCreditsLimitForTier(effectiveTier);

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'subscriptionActive': subscriptionActive,
      'subscriptionTier': subscriptionTier.name,
      if (subscriptionExpireDate != null)
        'subscriptionExpireDate': subscriptionExpireDate,
      if (autoRenew != null) 'autoRenew': autoRenew!.toJson(),
      if (iapAccountToken != null) 'iapAccountToken': iapAccountToken,
    };
  }
}
