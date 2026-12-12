/// Catalog row from `GET /api/v1/subscriptions/plans`.
library;

import 'package:enjoy_player/core/json/json_cast.dart';

class SubscriptionPlan {
  const SubscriptionPlan({
    required this.id,
    required this.tier,
    required this.interval,
    required this.amount,
    this.currency = 'USD',
    this.currencyNote,
    this.dailyCredits,
  });

  factory SubscriptionPlan.fromJson(Map<String, dynamic> json) {
    final rawCurrency = json['currency']?.toString().trim();
    return SubscriptionPlan(
      id: json['id']?.toString() ?? '',
      tier: json['tier']?.toString() ?? 'pro',
      interval: json['interval']?.toString() ?? '',
      amount: numOrZero(json['amount']),
      currency: (rawCurrency == null || rawCurrency.isEmpty)
          ? 'USD'
          : rawCurrency.toUpperCase(),
      currencyNote: json['currencyNote']?.toString(),
      dailyCredits: intFromJson(json['dailyCredits']),
    );
  }

  final String id;
  final String tier;
  final String interval;
  final num amount;
  final String currency;
  final String? currencyNote;
  final int? dailyCredits;

  bool get isMonthly => interval == 'month';
  bool get isYearly => interval == 'year';

  Map<String, dynamic> toJson() => {
    'id': id,
    'tier': tier,
    'interval': interval,
    'amount': amount,
    'currency': currency,
    if (currencyNote != null) 'currencyNote': currencyNote,
    if (dailyCredits != null) 'dailyCredits': dailyCredits,
  };
}
