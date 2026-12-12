/// Nested auto-renew snapshot from `GET /api/v1/subscriptions`.
library;

import 'package:enjoy_player/core/json/json_cast.dart';

class AutoRenewBilling {
  const AutoRenewBilling({
    required this.active,
    required this.provider,
    required this.status,
    required this.autoRenew,
    this.currentPeriodEnd,
    required this.cancelAtPeriodEnd,
    this.payUrl,
    this.managementUrl,
    this.planId,
    required this.tier,
    required this.interval,
    this.amount,
    this.currency = 'USD',
  });

  factory AutoRenewBilling.fromJson(Map<String, dynamic> json) {
    final rawCurrency = json['currency']?.toString().trim();
    return AutoRenewBilling(
      active: json['active'] == true,
      provider: json['provider']?.toString() ?? '',
      status: json['status']?.toString() ?? '',
      autoRenew: json['autoRenew'] == true,
      currentPeriodEnd: json['currentPeriodEnd'] as String?,
      cancelAtPeriodEnd: json['cancelAtPeriodEnd'] == true,
      payUrl: json['payUrl'] as String?,
      managementUrl: json['managementUrl'] as String?,
      planId: json['planId']?.toString(),
      tier: json['tier']?.toString() ?? 'pro',
      interval: json['interval']?.toString() ?? '',
      amount: numOrNull(json['amount']),
      currency: (rawCurrency == null || rawCurrency.isEmpty)
          ? 'USD'
          : rawCurrency.toUpperCase(),
    );
  }

  final bool active;
  final String provider;
  final String status;
  final bool autoRenew;
  final String? currentPeriodEnd;
  final bool cancelAtPeriodEnd;
  final String? payUrl;
  final String? managementUrl;
  final String? planId;
  final String tier;
  final String interval;
  final num? amount;
  final String currency;

  /// Whether the subscription is billed through Apple App Store or Google Play.
  bool get isStoreManaged => provider == 'apple' || provider == 'google_play';

  /// Whether the user can request cancel-at-period-end through the API.
  bool get isCancelable =>
      !isStoreManaged &&
      autoRenew &&
      !cancelAtPeriodEnd &&
      status != 'ended' &&
      status != 'canceled';

  /// Actively billed auto-renew (not already set to end at period close).
  ///
  /// Used to hide prepaid / one-time purchase options that do not make sense
  /// alongside a living recurring subscription.
  bool get isActivelyRenewing =>
      active &&
      autoRenew &&
      !cancelAtPeriodEnd &&
      status != 'ended' &&
      status != 'canceled';

  bool get isIncomplete => status == 'incomplete';

  Map<String, dynamic> toJson() => {
    'active': active,
    'provider': provider,
    'status': status,
    'autoRenew': autoRenew,
    if (currentPeriodEnd != null) 'currentPeriodEnd': currentPeriodEnd,
    'cancelAtPeriodEnd': cancelAtPeriodEnd,
    if (payUrl != null) 'payUrl': payUrl,
    if (managementUrl != null) 'managementUrl': managementUrl,
    if (planId != null) 'planId': planId,
    'tier': tier,
    'interval': interval,
    if (amount != null) 'amount': amount,
    'currency': currency,
  };
}
