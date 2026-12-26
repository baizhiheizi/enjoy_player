import 'package:enjoy_player/features/subscription/domain/subscription_tier.dart';
import 'package:enjoy_player/features/subscription/domain/payment_session.dart';
import 'package:enjoy_player/features/subscription/domain/payment_processor.dart';
import 'package:enjoy_player/features/subscription/domain/subscription_status.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('dailyCreditsLimitForTier', () {
    test('maps each tier to its daily pool', () {
      expect(dailyCreditsLimitForTier(SubscriptionTier.pro), 60_000);
      expect(dailyCreditsLimitForTier(SubscriptionTier.lite), 20_000);
      expect(dailyCreditsLimitForTier(SubscriptionTier.free), 1_000);
    });
  });

  group('SubscriptionStatus.fromJson', () {
    test('parses pro active status', () {
      final status = SubscriptionStatus.fromJson({
        'subscriptionActive': true,
        'subscriptionTier': 'pro',
        'subscriptionExpireDate': '2026-12-31T00:00:00.000Z',
      });

      expect(status.subscriptionActive, isTrue);
      expect(status.subscriptionTier, SubscriptionTier.pro);
      expect(status.effectiveTier, SubscriptionTier.pro);
      expect(status.dailyCreditsLimit, 60_000);
      expect(status.isPro, isTrue);
    });

    test('parses lite active status', () {
      final status = SubscriptionStatus.fromJson({
        'subscriptionActive': true,
        'subscriptionTier': 'lite',
        'subscriptionExpireDate': '2026-12-31T00:00:00.000Z',
      });

      expect(status.subscriptionActive, isTrue);
      expect(status.subscriptionTier, SubscriptionTier.lite);
      expect(status.effectiveTier, SubscriptionTier.lite);
      expect(status.dailyCreditsLimit, 20_000);
      expect(status.isLite, isTrue);
    });

    test('defaults unknown tier to free', () {
      final status = SubscriptionStatus.fromJson({
        'subscriptionActive': false,
        'subscriptionTier': 'unknown',
      });

      expect(status.subscriptionTier, SubscriptionTier.free);
      expect(status.effectiveTier, SubscriptionTier.free);
      expect(status.dailyCreditsLimit, 1_000);
    });

    test('expired pro uses free effective tier and daily credits limit', () {
      final status = SubscriptionStatus.fromJson({
        'subscriptionActive': false,
        'subscriptionTier': 'pro',
        'subscriptionExpireDate': '2020-01-01T00:00:00.000Z',
      });

      expect(status.isPro, isFalse);
      expect(status.effectiveTier, SubscriptionTier.free);
      expect(status.dailyCreditsLimit, 1_000);
    });

    test('expired lite uses free effective tier and daily credits limit', () {
      final status = SubscriptionStatus.fromJson({
        'subscriptionActive': false,
        'subscriptionTier': 'lite',
        'subscriptionExpireDate': '2026-11-11T00:00:00.000Z',
      });

      expect(status.isLite, isFalse);
      expect(status.effectiveTier, SubscriptionTier.free);
      expect(status.dailyCreditsLimit, 1_000);
    });

    test('parses nested autoRenew', () {
      final status = SubscriptionStatus.fromJson({
        'subscriptionActive': true,
        'subscriptionTier': 'pro',
        'autoRenew': {
          'active': true,
          'provider': 'stripe',
          'status': 'active',
          'autoRenew': true,
          'cancelAtPeriodEnd': false,
          'interval': 'year',
          'amount': 99.99,
          'tier': 'pro',
        },
      });
      expect(status.autoRenew?.interval, 'year');
      expect(status.autoRenew?.amount, 99.99);
      expect(status.hasActiveAutoRenewPlan, isTrue);
    });

    test('null autoRenew for prepaid-only', () {
      final status = SubscriptionStatus.fromJson({
        'subscriptionActive': true,
        'subscriptionTier': 'pro',
        'autoRenew': null,
      });
      expect(status.autoRenew, isNull);
      expect(status.hasActiveAutoRenewPlan, isFalse);
    });

    test('cancel-at-period-end is not actively renewing', () {
      final status = SubscriptionStatus.fromJson({
        'subscriptionActive': true,
        'subscriptionTier': 'pro',
        'autoRenew': {
          'active': true,
          'provider': 'stripe',
          'status': 'active',
          'autoRenew': false,
          'cancelAtPeriodEnd': true,
          'interval': 'month',
          'tier': 'pro',
        },
      });
      expect(status.hasActiveAutoRenewPlan, isFalse);
      expect(status.isStoreManaged, isFalse);
      expect(status.hasActiveStoreManagedPlan, isFalse);
    });

    test('detects active store-managed subscription', () {
      final status = SubscriptionStatus.fromJson({
        'subscriptionActive': true,
        'subscriptionTier': 'pro',
        'autoRenew': {
          'active': true,
          'provider': 'apple',
          'status': 'active',
          'autoRenew': false,
          'cancelAtPeriodEnd': true,
          'managementUrl': 'https://apps.apple.com/account/subscriptions',
          'currency': 'SGD',
          'interval': 'year',
          'tier': 'pro',
        },
      });
      expect(status.isStoreManaged, isTrue);
      expect(status.hasActiveStoreManagedPlan, isTrue);
      expect(status.autoRenew?.isCancelable, isFalse);
      expect(status.autoRenew?.currency, 'SGD');
    });

    test('parses server-issued iapAccountToken and ignores blank values', () {
      final valid = SubscriptionStatus.fromJson({
        'subscriptionActive': false,
        'subscriptionTier': 'free',
        'iapAccountToken': '  test-iap-token-1  ',
      });
      final blank = SubscriptionStatus.fromJson({
        'subscriptionActive': false,
        'subscriptionTier': 'free',
        'iapAccountToken': '   ',
      });

      expect(valid.iapAccountToken, 'test-iap-token-1');
      expect(blank.iapAccountToken, isNull);
    });
  });

  group('PaymentSession.fromJson', () {
    test('parses checkout session', () {
      final session = PaymentSession.fromJson({
        'id': 'pay-1',
        'paymentType': 'subscription',
        'processor': 'stripe',
        'status': 'pending',
        'payUrl': 'https://checkout.example.com',
        'createdAt': '2026-06-30T00:00:00.000Z',
      });

      expect(session.processor, PaymentProcessor.stripe);
      expect(session.status, PaymentStatus.pending);
      expect(session.payUrl, 'https://checkout.example.com');
    });
  });
}
