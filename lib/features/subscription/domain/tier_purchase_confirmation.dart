/// Pending-purchase tracking state and pure confirmation rules for tier
/// reconciliation.
library;

import 'package:enjoy_player/features/subscription/domain/auto_renew_billing.dart';
import 'package:enjoy_player/features/subscription/domain/subscription_status.dart';
import 'package:enjoy_player/features/subscription/domain/subscription_tier.dart';

enum PendingPurchaseKind { subscription, creditsPackage }

enum TierResumeResult {
  none,
  packageVerified,
  packageTimeout,
  subscriptionTimeout,
}

/// Maps an eager resume reconciliation outcome to the UI resume result.
TierResumeResult resolveTierResumeResult({
  required PendingPurchaseKind pendingKind,
  required bool? confirmed,
}) {
  if (confirmed == null) return TierResumeResult.none;
  if (pendingKind == PendingPurchaseKind.creditsPackage) {
    return confirmed
        ? TierResumeResult.packageVerified
        : TierResumeResult.packageTimeout;
  }
  return confirmed
      ? TierResumeResult.none
      : TierResumeResult.subscriptionTimeout;
}

/// Whether [after] represents an expiration date strictly later than [before].
bool hasSubscriptionExpireDateAdvanced(String? before, String? after) {
  if (after == null || after == before) return false;
  if (before == null) return true;
  final beforeDate = DateTime.tryParse(before);
  final afterDate = DateTime.tryParse(after);
  if (beforeDate != null && afterDate != null) {
    return afterDate.isAfter(beforeDate);
  }
  return true;
}

/// Whether [after] represents an activated or extended auto-renew state
/// compared to [before].
bool hasAutoRenewBillingAdvanced(
  AutoRenewBilling? before,
  AutoRenewBilling? after,
) {
  if (after == null || after.isIncomplete || !after.active) return false;
  if (before == null) {
    return after.isActivelyRenewing || after.status == 'active';
  }
  if (!before.isActivelyRenewing && after.isActivelyRenewing) return true;
  if (before.status != after.status &&
      after.status == 'active' &&
      after.isActivelyRenewing) {
    return true;
  }
  final beforeEnd = DateTime.tryParse(before.currentPeriodEnd ?? '');
  final afterEnd = DateTime.tryParse(after.currentPeriodEnd ?? '');
  if (after.isActivelyRenewing &&
      afterEnd != null &&
      (beforeEnd == null || afterEnd.isAfter(beforeEnd))) {
    return true;
  }
  if (before.isActivelyRenewing &&
      after.isActivelyRenewing &&
      (before.planId != after.planId ||
          before.tier != after.tier ||
          before.interval != after.interval)) {
    return true;
  }
  return false;
}

/// Tracks the pre-checkout baseline and consecutive poll samples for an
/// in-flight subscription or credits-package purchase.
final class TierPurchaseConfirmationTracker {
  PendingPurchaseKind? _pendingKind;

  String? _pendingPackageId;
  int? _packageBaselinePermanent;
  int? _packageExpectedCredits;
  int? _packageLastSamplePermanent;

  SubscriptionTier? _pendingSubscriptionTargetTier;
  SubscriptionTier? _pendingSubscriptionBaselineTier;
  bool _pendingSubscriptionHasBaselineStatus = false;
  String? _pendingSubscriptionBaselineExpireDate;
  AutoRenewBilling? _pendingSubscriptionBaselineAutoRenew;
  SubscriptionStatus? _subscriptionLastSample;

  PendingPurchaseKind? get pendingKind => _pendingKind;

  bool get hasPendingPurchase => _pendingKind != null;

  bool get hasPendingSubscriptionPurchase =>
      _pendingKind == PendingPurchaseKind.subscription;

  bool get hasPendingPackagePurchase =>
      _pendingKind == PendingPurchaseKind.creditsPackage;

  String? get pendingPackageId => _pendingPackageId;

  void markSubscriptionPending({
    SubscriptionTier? targetTier,
    SubscriptionStatus? baselineStatus,
    SubscriptionTier? fallbackTier,
    String? fallbackExpireDate,
  }) {
    _pendingKind = PendingPurchaseKind.subscription;
    _pendingSubscriptionTargetTier = targetTier;
    _clearPackageState();
    _pendingSubscriptionHasBaselineStatus = baselineStatus != null;
    _pendingSubscriptionBaselineTier =
        baselineStatus?.effectiveTier ?? fallbackTier;
    _pendingSubscriptionBaselineExpireDate =
        baselineStatus?.subscriptionExpireDate ?? fallbackExpireDate;
    _pendingSubscriptionBaselineAutoRenew = baselineStatus?.autoRenew;
    _subscriptionLastSample = null;
  }

  void markPackagePending({
    required String? packageId,
    required int expectedCredits,
    int? baselinePermanent,
  }) {
    _pendingKind = PendingPurchaseKind.creditsPackage;
    _clearSubscriptionState();
    _pendingPackageId = packageId;
    _packageExpectedCredits = expectedCredits;
    _packageBaselinePermanent = baselinePermanent;
    _packageLastSamplePermanent = null;
  }

  void clear() {
    _pendingKind = null;
    _clearSubscriptionState();
    _clearPackageState();
  }

  bool confirmSubscriptionStatus(SubscriptionStatus status) {
    if (!status.isPaidTier) return false;
    final target = _pendingSubscriptionTargetTier;
    if (target == null) return true;
    if (status.effectiveTier != target) return false;
    final baseline = _pendingSubscriptionBaselineTier;
    if (baseline == null || baseline != target) return true;
    return _sameTierAdvanced(status);
  }

  bool confirmPackageBalance(int permanentAvailable) {
    final expected = _packageExpectedCredits ?? 0;
    final baseline = _packageBaselinePermanent;
    if (baseline != null) {
      final delta = permanentAvailable - baseline;
      return delta >= expected && delta > 0;
    }
    final previous = _packageLastSamplePermanent;
    _packageLastSamplePermanent = permanentAvailable;
    if (previous == null) return false;
    final delta = permanentAvailable - previous;
    return delta >= expected && delta > 0;
  }

  bool _sameTierAdvanced(SubscriptionStatus status) {
    final hasStatusBaseline = _pendingSubscriptionHasBaselineStatus;
    final hasBaseline =
        hasStatusBaseline ||
        _pendingSubscriptionBaselineExpireDate != null ||
        _pendingSubscriptionBaselineAutoRenew != null;
    if (hasBaseline) {
      if (hasSubscriptionExpireDateAdvanced(
        _pendingSubscriptionBaselineExpireDate,
        status.subscriptionExpireDate,
      )) {
        return true;
      }
      if (hasStatusBaseline) {
        return hasAutoRenewBillingAdvanced(
          _pendingSubscriptionBaselineAutoRenew,
          status.autoRenew,
        );
      }
      final previous = _subscriptionLastSample;
      _subscriptionLastSample = status;
      if (previous == null) return false;
      return hasAutoRenewBillingAdvanced(previous.autoRenew, status.autoRenew);
    }
    final previous = _subscriptionLastSample;
    _subscriptionLastSample = status;
    if (previous == null) return false;
    return hasSubscriptionExpireDateAdvanced(
          previous.subscriptionExpireDate,
          status.subscriptionExpireDate,
        ) ||
        hasAutoRenewBillingAdvanced(previous.autoRenew, status.autoRenew);
  }

  void _clearSubscriptionState() {
    _pendingSubscriptionTargetTier = null;
    _pendingSubscriptionBaselineTier = null;
    _pendingSubscriptionHasBaselineStatus = false;
    _pendingSubscriptionBaselineExpireDate = null;
    _pendingSubscriptionBaselineAutoRenew = null;
    _subscriptionLastSample = null;
  }

  void _clearPackageState() {
    _pendingPackageId = null;
    _packageBaselinePermanent = null;
    _packageExpectedCredits = null;
    _packageLastSamplePermanent = null;
  }
}
