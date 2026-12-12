/// Verification responses from `POST /api/v1/iap/{apple,google_play}/verify`.
library;

import 'package:enjoy_player/core/json/json_cast.dart';
import 'package:enjoy_player/features/subscription/domain/subscription_status.dart';

class IapVerifyResult {
  const IapVerifyResult({
    required this.kind,
    required this.productId,
    this.transactionId,
    this.subscription,
    this.packageId,
    this.creditsGranted,
    this.permanentAvailable,
    this.idempotentReplay = false,
  });

  factory IapVerifyResult.fromJson(Map<String, dynamic> json) {
    final subscriptionMap = castJsonObjectOrNull(json['subscription']);
    return IapVerifyResult(
      kind: json['kind']?.toString() ?? '',
      productId: json['productId']?.toString() ?? '',
      transactionId:
          json['transactionId']?.toString() ?? json['orderId']?.toString(),
      subscription: subscriptionMap != null
          ? SubscriptionStatus.fromJson(subscriptionMap)
          : null,
      packageId: json['packageId']?.toString(),
      creditsGranted: intFromJson(json['creditsGranted']),
      permanentAvailable: intFromJson(json['permanentAvailable']),
      idempotentReplay: json['idempotentReplay'] == true,
    );
  }

  final String kind;
  final String productId;
  final String? transactionId;
  final SubscriptionStatus? subscription;
  final String? packageId;
  final int? creditsGranted;
  final int? permanentAvailable;
  final bool idempotentReplay;

  bool get isSubscription => kind == 'subscription';
  bool get isConsumable => kind == 'consumable';
}
