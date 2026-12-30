import 'package:enjoy_player/features/subscription/domain/iap_verify_result.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('IapVerifyResult sealed hierarchy', () {
    test('fromJson returns IapSubscriptionVerifyResult for subscription', () {
      final result = IapVerifyResult.fromJson({
        'kind': 'subscription',
        'productId': 'enjoy_pro_yearly',
        'orderId': 'ord-1',
        'idempotentReplay': true,
        'subscription': {'subscriptionActive': true, 'subscriptionTier': 'pro'},
      });
      expect(result, isA<IapSubscriptionVerifyResult>());
      expect(result.isSubscription, isTrue);
      expect(result.isConsumable, isFalse);
      expect(result.kind, 'subscription');
      expect(result.transactionId, 'ord-1');
      expect(result.idempotentReplay, isTrue);
      final label = switch (result) {
        IapSubscriptionVerifyResult(:final subscription) =>
          subscription?.subscriptionActive == true ? 'active' : 'inactive',
        IapConsumableVerifyResult() => 'consumable',
        IapUnknownVerifyResult() => 'unknown',
      };
      expect(label, 'active');
    });

    test('fromJson returns IapConsumableVerifyResult for consumable', () {
      final result = IapVerifyResult.fromJson({
        'kind': 'consumable',
        'productId': 'enjoy_credits_starter',
        'transactionId': 'tx-9',
        'packageId': 'pkg-starter',
        'creditsGranted': 1000,
        'permanentAvailable': 2500,
      });
      expect(result, isA<IapConsumableVerifyResult>());
      expect(result.isConsumable, isTrue);
      expect(result.isSubscription, isFalse);
      final consumable = result as IapConsumableVerifyResult;
      expect(consumable.packageId, 'pkg-starter');
      expect(consumable.creditsGranted, 1000);
      expect(consumable.permanentAvailable, 2500);
    });

    test('fromJson returns IapUnknownVerifyResult for unknown kind', () {
      final result = IapVerifyResult.fromJson({
        'kind': 'mystery',
        'productId': 'prod-x',
      });
      expect(result, isA<IapUnknownVerifyResult>());
      expect(result.kind, 'mystery');
      expect(result.isSubscription, isFalse);
      expect(result.isConsumable, isFalse);
    });
  });
}
