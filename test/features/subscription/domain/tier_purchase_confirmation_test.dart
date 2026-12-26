import 'package:enjoy_player/features/subscription/domain/auto_renew_billing.dart';
import 'package:enjoy_player/features/subscription/domain/subscription_status.dart';
import 'package:enjoy_player/features/subscription/domain/subscription_tier.dart';
import 'package:enjoy_player/features/subscription/domain/tier_purchase_confirmation.dart';
import 'package:flutter_test/flutter_test.dart';

AutoRenewBilling _billing({
  bool active = true,
  String provider = 'stripe',
  String status = 'active',
  bool autoRenew = true,
  String? currentPeriodEnd,
  bool cancelAtPeriodEnd = false,
  String? planId = 'plan-1',
  String tier = 'pro',
  String interval = 'month',
}) => AutoRenewBilling(
  active: active,
  provider: provider,
  status: status,
  autoRenew: autoRenew,
  currentPeriodEnd: currentPeriodEnd,
  cancelAtPeriodEnd: cancelAtPeriodEnd,
  planId: planId,
  tier: tier,
  interval: interval,
);

SubscriptionStatus _status({
  bool active = true,
  SubscriptionTier tier = SubscriptionTier.pro,
  String? expireDate,
  AutoRenewBilling? autoRenew,
}) => SubscriptionStatus(
  subscriptionActive: active,
  subscriptionTier: tier,
  subscriptionExpireDate: expireDate,
  autoRenew: autoRenew,
);

void main() {
  group('resolveTierResumeResult', () {
    test('returns none when reconcile skipped (confirmed is null)', () {
      expect(
        resolveTierResumeResult(
          pendingKind: PendingPurchaseKind.creditsPackage,
          confirmed: null,
        ),
        TierResumeResult.none,
      );
      expect(
        resolveTierResumeResult(
          pendingKind: PendingPurchaseKind.subscription,
          confirmed: null,
        ),
        TierResumeResult.none,
      );
    });

    test('maps package verification and timeout outcomes', () {
      expect(
        resolveTierResumeResult(
          pendingKind: PendingPurchaseKind.creditsPackage,
          confirmed: true,
        ),
        TierResumeResult.packageVerified,
      );
      expect(
        resolveTierResumeResult(
          pendingKind: PendingPurchaseKind.creditsPackage,
          confirmed: false,
        ),
        TierResumeResult.packageTimeout,
      );
    });

    test('maps subscription confirmation and timeout outcomes', () {
      expect(
        resolveTierResumeResult(
          pendingKind: PendingPurchaseKind.subscription,
          confirmed: true,
        ),
        TierResumeResult.none,
      );
      expect(
        resolveTierResumeResult(
          pendingKind: PendingPurchaseKind.subscription,
          confirmed: false,
        ),
        TierResumeResult.subscriptionTimeout,
      );
    });
  });

  group('hasSubscriptionExpireDateAdvanced', () {
    test('rejects null or identical after date', () {
      expect(hasSubscriptionExpireDateAdvanced(null, null), isFalse);
      expect(
        hasSubscriptionExpireDateAdvanced('2026-06-01T00:00:00Z', null),
        isFalse,
      );
      expect(
        hasSubscriptionExpireDateAdvanced(
          '2026-06-01T00:00:00Z',
          '2026-06-01T00:00:00Z',
        ),
        isFalse,
      );
    });

    test('accepts any non-null date when before is null', () {
      expect(
        hasSubscriptionExpireDateAdvanced(null, '2026-06-01T00:00:00Z'),
        isTrue,
      );
    });

    test('compares parsed ISO timestamps strictly', () {
      expect(
        hasSubscriptionExpireDateAdvanced(
          '2026-06-01T00:00:00Z',
          '2026-07-01T00:00:00Z',
        ),
        isTrue,
      );
      expect(
        hasSubscriptionExpireDateAdvanced(
          '2026-07-01T00:00:00Z',
          '2026-06-01T00:00:00Z',
        ),
        isFalse,
      );
    });

    test('treats differing unparseable date strings as advanced', () {
      expect(
        hasSubscriptionExpireDateAdvanced('opaque-v1', 'opaque-v2'),
        isTrue,
      );
    });
  });

  group('hasAutoRenewBillingAdvanced', () {
    test('rejects null, incomplete, or inactive after billing', () {
      expect(hasAutoRenewBillingAdvanced(null, null), isFalse);
      expect(
        hasAutoRenewBillingAdvanced(null, _billing(status: 'incomplete')),
        isFalse,
      );
      expect(
        hasAutoRenewBillingAdvanced(null, _billing(active: false)),
        isFalse,
      );
    });

    test('confirms new active auto-renew when before is null', () {
      expect(hasAutoRenewBillingAdvanced(null, _billing()), isTrue);
      expect(
        hasAutoRenewBillingAdvanced(
          null,
          _billing(autoRenew: false, status: 'active'),
        ),
        isTrue,
      );
      expect(
        hasAutoRenewBillingAdvanced(
          null,
          _billing(autoRenew: false, status: 'trialing'),
        ),
        isFalse,
      );
    });

    test('detects transition to actively renewing', () {
      final before = _billing(cancelAtPeriodEnd: true);
      final after = _billing(cancelAtPeriodEnd: false);
      expect(hasAutoRenewBillingAdvanced(before, after), isTrue);
    });

    test('detects period end extension', () {
      final before = _billing(currentPeriodEnd: '2026-06-01T00:00:00Z');
      final later = _billing(currentPeriodEnd: '2026-07-01T00:00:00Z');
      final same = _billing(currentPeriodEnd: '2026-06-01T00:00:00Z');
      expect(hasAutoRenewBillingAdvanced(before, later), isTrue);
      expect(hasAutoRenewBillingAdvanced(before, same), isFalse);
    });

    test('detects plan, tier, or interval change while actively renewing', () {
      final base = _billing();
      expect(
        hasAutoRenewBillingAdvanced(base, _billing(planId: 'plan-2')),
        isTrue,
      );
      expect(hasAutoRenewBillingAdvanced(base, _billing(tier: 'lite')), isTrue);
      expect(
        hasAutoRenewBillingAdvanced(base, _billing(interval: 'year')),
        isTrue,
      );
      expect(hasAutoRenewBillingAdvanced(base, _billing()), isFalse);
    });
  });

  group('TierPurchaseConfirmationTracker', () {
    test('starts empty and tracks pending kind transitions and clear', () {
      final tracker = TierPurchaseConfirmationTracker();
      expect(tracker.hasPendingPurchase, isFalse);
      expect(tracker.hasPendingSubscriptionPurchase, isFalse);
      expect(tracker.hasPendingPackagePurchase, isFalse);
      expect(tracker.pendingKind, isNull);
      expect(tracker.pendingPackageId, isNull);

      tracker.markPackagePending(
        packageId: 'pkg-100',
        expectedCredits: 100,
        baselinePermanent: 50,
      );
      expect(tracker.hasPendingPurchase, isTrue);
      expect(tracker.hasPendingPackagePurchase, isTrue);
      expect(tracker.hasPendingSubscriptionPurchase, isFalse);
      expect(tracker.pendingPackageId, 'pkg-100');

      tracker.markSubscriptionPending(targetTier: SubscriptionTier.pro);
      expect(tracker.hasPendingSubscriptionPurchase, isTrue);
      expect(tracker.hasPendingPackagePurchase, isFalse);
      expect(tracker.pendingPackageId, isNull);

      tracker.clear();
      expect(tracker.hasPendingPurchase, isFalse);
      expect(tracker.pendingKind, isNull);
    });

    test('confirms any paid tier when targetTier is omitted', () {
      final tracker = TierPurchaseConfirmationTracker();
      tracker.markSubscriptionPending();

      expect(
        tracker.confirmSubscriptionStatus(_status(tier: SubscriptionTier.free)),
        isFalse,
      );
      expect(
        tracker.confirmSubscriptionStatus(
          _status(tier: SubscriptionTier.pro, active: false),
        ),
        isFalse,
      );
      expect(
        tracker.confirmSubscriptionStatus(_status(tier: SubscriptionTier.lite)),
        isTrue,
      );
    });

    test('waits for target tier on upgrade from lower tier', () {
      final tracker = TierPurchaseConfirmationTracker();
      tracker.markSubscriptionPending(
        targetTier: SubscriptionTier.pro,
        baselineStatus: _status(tier: SubscriptionTier.lite),
      );

      expect(
        tracker.confirmSubscriptionStatus(_status(tier: SubscriptionTier.lite)),
        isFalse,
      );
      expect(
        tracker.confirmSubscriptionStatus(_status(tier: SubscriptionTier.pro)),
        isTrue,
      );
    });

    test('requires expire date or auto-renew advance on same-tier renewal', () {
      final tracker = TierPurchaseConfirmationTracker();
      tracker.markSubscriptionPending(
        targetTier: SubscriptionTier.pro,
        baselineStatus: _status(
          tier: SubscriptionTier.pro,
          expireDate: '2026-06-01T00:00:00Z',
          autoRenew: _billing(currentPeriodEnd: '2026-06-01T00:00:00Z'),
        ),
      );

      expect(
        tracker.confirmSubscriptionStatus(
          _status(
            tier: SubscriptionTier.pro,
            expireDate: '2026-06-01T00:00:00Z',
            autoRenew: _billing(currentPeriodEnd: '2026-06-01T00:00:00Z'),
          ),
        ),
        isFalse,
      );
      expect(
        tracker.confirmSubscriptionStatus(
          _status(
            tier: SubscriptionTier.pro,
            expireDate: '2026-07-01T00:00:00Z',
          ),
        ),
        isTrue,
      );
    });

    test(
      'compares consecutive auto-renew samples with profile-only fallback',
      () {
        final tracker = TierPurchaseConfirmationTracker();
        tracker.markSubscriptionPending(
          targetTier: SubscriptionTier.pro,
          fallbackTier: SubscriptionTier.pro,
          fallbackExpireDate: '2026-06-01T00:00:00Z',
        );

        expect(
          tracker.confirmSubscriptionStatus(
            _status(
              tier: SubscriptionTier.pro,
              expireDate: '2026-06-01T00:00:00Z',
              autoRenew: _billing(cancelAtPeriodEnd: true),
            ),
          ),
          isFalse,
        );
        expect(
          tracker.confirmSubscriptionStatus(
            _status(
              tier: SubscriptionTier.pro,
              expireDate: '2026-06-01T00:00:00Z',
              autoRenew: _billing(cancelAtPeriodEnd: false),
            ),
          ),
          isTrue,
        );
      },
    );

    test('uses consecutive samples when same-tier has no baseline details', () {
      final tracker = TierPurchaseConfirmationTracker();
      tracker.markSubscriptionPending(
        targetTier: SubscriptionTier.pro,
        fallbackTier: SubscriptionTier.pro,
      );

      expect(
        tracker.confirmSubscriptionStatus(
          _status(
            tier: SubscriptionTier.pro,
            expireDate: '2026-06-01T00:00:00Z',
          ),
        ),
        isFalse,
      );
      expect(
        tracker.confirmSubscriptionStatus(
          _status(
            tier: SubscriptionTier.pro,
            expireDate: '2026-07-01T00:00:00Z',
          ),
        ),
        isTrue,
      );
    });

    test('confirms credits package against baseline permanent balance', () {
      final tracker = TierPurchaseConfirmationTracker();
      tracker.markPackagePending(
        packageId: 'pkg-500',
        expectedCredits: 500,
        baselinePermanent: 1000,
      );

      expect(tracker.confirmPackageBalance(1000), isFalse);
      expect(tracker.confirmPackageBalance(1499), isFalse);
      expect(tracker.confirmPackageBalance(1500), isTrue);
    });

    test('requires strictly positive delta even when expectedCredits is 0', () {
      final tracker = TierPurchaseConfirmationTracker();
      tracker.markPackagePending(
        packageId: 'pkg-0',
        expectedCredits: 0,
        baselinePermanent: 100,
      );

      expect(tracker.confirmPackageBalance(100), isFalse);
      expect(tracker.confirmPackageBalance(101), isTrue);
    });

    test('detects consecutive growth when package baseline is absent', () {
      final tracker = TierPurchaseConfirmationTracker();
      tracker.markPackagePending(packageId: 'pkg-200', expectedCredits: 200);

      expect(tracker.confirmPackageBalance(300), isFalse);
      expect(tracker.confirmPackageBalance(300), isFalse);
      expect(tracker.confirmPackageBalance(500), isTrue);
    });
  });
}
