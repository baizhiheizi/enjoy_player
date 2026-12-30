/// Verification responses from `POST /api/v1/iap/{apple,google_play}/verify`.
library;

import 'package:enjoy_player/core/json/json_cast.dart';
import 'package:enjoy_player/features/subscription/domain/subscription_status.dart';

sealed class IapVerifyResult {
  const IapVerifyResult({
    required this.productId,
    this.transactionId,
    this.idempotentReplay = false,
  });

  factory IapVerifyResult.fromJson(Map<String, dynamic> json) {
    final kind = json['kind']?.toString() ?? '';
    final productId = json['productId']?.toString() ?? '';
    final transactionId =
        json['transactionId']?.toString() ?? json['orderId']?.toString();
    final idempotentReplay = json['idempotentReplay'] == true;
    return switch (kind) {
      'subscription' => IapSubscriptionVerifyResult(
        productId: productId,
        transactionId: transactionId,
        subscription: switch (castJsonObjectOrNull(json['subscription'])) {
          final map? => SubscriptionStatus.fromJson(map),
          null => null,
        },
        idempotentReplay: idempotentReplay,
      ),
      'consumable' => IapConsumableVerifyResult(
        productId: productId,
        transactionId: transactionId,
        packageId: json['packageId']?.toString(),
        creditsGranted: intFromJson(json['creditsGranted']),
        permanentAvailable: intFromJson(json['permanentAvailable']),
        idempotentReplay: idempotentReplay,
      ),
      _ => IapUnknownVerifyResult(
        kind: kind,
        productId: productId,
        transactionId: transactionId,
        idempotentReplay: idempotentReplay,
      ),
    };
  }

  final String productId;
  final String? transactionId;
  final bool idempotentReplay;

  String get kind;
  bool get isSubscription => this is IapSubscriptionVerifyResult;
  bool get isConsumable => this is IapConsumableVerifyResult;
}

final class IapSubscriptionVerifyResult extends IapVerifyResult {
  const IapSubscriptionVerifyResult({
    required super.productId,
    super.transactionId,
    this.subscription,
    super.idempotentReplay,
  });

  final SubscriptionStatus? subscription;

  @override
  String get kind => 'subscription';
}

final class IapConsumableVerifyResult extends IapVerifyResult {
  const IapConsumableVerifyResult({
    required super.productId,
    super.transactionId,
    this.packageId,
    this.creditsGranted,
    this.permanentAvailable,
    super.idempotentReplay,
  });

  final String? packageId;
  final int? creditsGranted;
  final int? permanentAvailable;

  @override
  String get kind => 'consumable';
}

final class IapUnknownVerifyResult extends IapVerifyResult {
  const IapUnknownVerifyResult({
    required this.kind,
    required super.productId,
    super.transactionId,
    super.idempotentReplay,
  });

  @override
  final String kind;
}
