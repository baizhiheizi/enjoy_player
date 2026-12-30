/// Result of `POST /api/v1/subscriptions/auto_renew`.
library;

import 'package:enjoy_player/core/json/json_cast.dart';

sealed class AutoRenewStartResult {
  const AutoRenewStartResult({
    required this.id,
    required this.provider,
    required this.status,
    required this.autoRenew,
    this.currentPeriodEnd,
    this.planId,
    required this.tier,
    required this.interval,
    this.priceAmount,
    this.priceInterval,
    this.currency = 'USD',
    this.currencyNote,
  });

  factory AutoRenewStartResult.fromJson(Map<String, dynamic> json) {
    final price = json['price'];
    Map<String, dynamic>? priceMap;
    if (price is Map) {
      priceMap = Map<String, dynamic>.from(price);
    }
    final rawCurrency = (priceMap?['currency'] ?? json['currency'])
        ?.toString()
        .trim();
    final currency = (rawCurrency == null || rawCurrency.isEmpty)
        ? 'USD'
        : rawCurrency.toUpperCase();
    final payUrl = json['payUrl'] as String?;
    final id = json['id']?.toString() ?? '';
    final provider = json['provider']?.toString() ?? '';
    final status = json['status']?.toString() ?? '';
    final autoRenew = json['autoRenew'] == true;
    final currentPeriodEnd = json['currentPeriodEnd'] as String?;
    final planId = json['planId']?.toString();
    final tier = json['tier']?.toString() ?? 'pro';
    final interval = json['interval']?.toString() ?? '';
    final priceAmount = numOrNull(priceMap?['amount'] ?? json['amount']);
    final priceInterval = priceMap?['interval']?.toString();
    final currencyNote = priceMap?['currencyNote']?.toString();
    if (payUrl != null && payUrl.isNotEmpty) {
      return AutoRenewCheckoutRequired(
        id: id,
        provider: provider,
        status: status,
        autoRenew: autoRenew,
        payUrl: payUrl,
        currentPeriodEnd: currentPeriodEnd,
        planId: planId,
        tier: tier,
        interval: interval,
        priceAmount: priceAmount,
        priceInterval: priceInterval,
        currency: currency,
        currencyNote: currencyNote,
      );
    }
    return AutoRenewActivated(
      id: id,
      provider: provider,
      status: status,
      autoRenew: autoRenew,
      currentPeriodEnd: currentPeriodEnd,
      planId: planId,
      tier: tier,
      interval: interval,
      priceAmount: priceAmount,
      priceInterval: priceInterval,
      currency: currency,
      currencyNote: currencyNote,
    );
  }

  final String id;
  final String provider;
  final String status;
  final bool autoRenew;
  final String? currentPeriodEnd;
  final String? planId;
  final String tier;
  final String interval;
  final num? priceAmount;
  final String? priceInterval;
  final String currency;
  final String? currencyNote;

  String? get payUrl;
}

final class AutoRenewCheckoutRequired extends AutoRenewStartResult {
  const AutoRenewCheckoutRequired({
    required super.id,
    required super.provider,
    required super.status,
    required super.autoRenew,
    required this.payUrl,
    super.currentPeriodEnd,
    super.planId,
    required super.tier,
    required super.interval,
    super.priceAmount,
    super.priceInterval,
    super.currency,
    super.currencyNote,
  });

  @override
  final String payUrl;
}

final class AutoRenewActivated extends AutoRenewStartResult {
  const AutoRenewActivated({
    required super.id,
    required super.provider,
    required super.status,
    required super.autoRenew,
    super.currentPeriodEnd,
    super.planId,
    required super.tier,
    required super.interval,
    super.priceAmount,
    super.priceInterval,
    super.currency,
    super.currencyNote,
  });

  @override
  String? get payUrl => null;
}
