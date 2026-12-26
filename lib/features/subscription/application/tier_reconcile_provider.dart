/// Reconciles the subscription tier with the server on app resume and cold
/// start, and owns the app-initiated purchase "pending" flag for eager polling.
library;

import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:enjoy_player/core/analytics/analytics.dart';
import 'package:enjoy_player/core/analytics/analytics_events.dart';
import 'package:enjoy_player/core/analytics/analytics_provider.dart';
import 'package:enjoy_player/core/application/single_flight_gate.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/riverpod/async_value_x.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/credits/application/credits_summary_provider.dart';
import 'package:enjoy_player/features/subscription/application/current_tier_provider.dart';
import 'package:enjoy_player/features/subscription/application/subscription_status_provider.dart';
import 'package:enjoy_player/features/subscription/domain/auto_renew_billing.dart';
import 'package:enjoy_player/features/subscription/domain/subscription_status.dart';

part 'tier_reconcile_provider.g.dart';

final Logger _log = logNamed('subscription.reconcile');

/// Minimum gap between non-eager reconciles to avoid hammering the API on
/// rapid background/foreground toggles (e.g. battery saver).
const _reconcileDebounce = Duration(seconds: 30);

/// Eager-poll cadence and budget after an app-initiated purchase.
const _eagerPollInterval = Duration(seconds: 3);
const _eagerPollTimeout = Duration(seconds: 30);

enum PendingPurchaseKind { subscription, creditsPackage }

enum TierResumeResult {
  none,
  packageVerified,
  packageTimeout,
  subscriptionTimeout,
}

/// Orchestrates tier reconciliation between the app and the Enjoy API.
///
/// Reconciliation refreshes *both* sources of truth consumed by
/// [currentTierProvider]: the cached profile ([authCtrlProvider], via
/// [AuthCtrl.refreshProfile]) and the live status
/// ([subscriptionStatusProvider]). This guarantees a tier change made on the
/// web (with or without an app-initiated checkout) surfaces in the app on the
/// next resume or cold start — see ADR-0041.
@Riverpod(keepAlive: true)
class TierReconcileCtrl extends _$TierReconcileCtrl {
  int get _accountEpoch => ref.read(accountSessionCtrlProvider).epoch;
  DateTime? _lastReconciledAt;
  final SingleFlightGate _reconcileGate = SingleFlightGate();
  PendingPurchaseKind? _pendingKind;
  bool _suppressUpgradeCelebration = false;

  @visibleForTesting
  DateTime Function() now = DateTime.now;

  /// Package id of the in-flight credits purchase — for the analytics
  /// completion event (the reconcile poller otherwise only knows credits).
  String? _pendingPackageId;
  int? _packageBaselinePermanent;
  int? _packageExpectedCredits;

  /// Last permanent balance observed while polling without a pre-checkout
  /// baseline. Used only for consecutive-sample growth detection — never
  /// promoted into [_packageBaselinePermanent] (that would lock in a
  /// post-grant balance and make verification impossible).
  int? _packageLastSamplePermanent;

  /// Target tier of the in-flight subscription checkout, when the caller knows
  /// which tier was purchased (null for store-driven refreshes).
  SubscriptionTier? _pendingSubscriptionTargetTier;
  SubscriptionTier? _pendingSubscriptionBaselineTier;
  bool _pendingSubscriptionHasBaselineStatus = false;
  String? _pendingSubscriptionBaselineExpireDate;
  AutoRenewBilling? _pendingSubscriptionBaselineAutoRenew;

  /// Last status sample observed while polling a same-tier transition with no
  /// captured baseline — mirrors [_packageLastSamplePermanent].
  SubscriptionStatus? _subscriptionLastSample;

  @override
  void build() {
    ref.listen(accountSessionCtrlProvider, (previous, next) {
      if (previous?.userId != null || next.userId == null) {
        _resetAccountScopedState();
      }
    });
  }

  void _resetAccountScopedState() {
    _pendingKind = null;
    _clearSubscriptionPendingState();
    _clearPackagePendingState();
    _lastReconciledAt = null;
    _suppressUpgradeCelebration = false;
  }

  bool consumeUpgradeCelebrationSuppression() {
    if (!_suppressUpgradeCelebration) return false;
    _suppressUpgradeCelebration = false;
    return true;
  }

  /// Whether an app-initiated purchase is awaiting confirmation.
  bool get hasPendingPurchase => _pendingKind != null;

  bool get hasPendingSubscriptionPurchase =>
      _pendingKind == PendingPurchaseKind.subscription;

  bool get hasPendingPackagePurchase =>
      _pendingKind == PendingPurchaseKind.creditsPackage;

  /// Mark that the user just launched external paid-tier checkout from the
  /// app, capturing the pre-checkout status as the confirmation baseline.
  ///
  /// [targetTier] is the tier the user is buying, when known. Eager polling
  /// waits for [SubscriptionStatus.effectiveTier] to reach it (or, for a
  /// same-tier extension / auto-renew switch, for the expiration date or
  /// auto-renew state to advance past the baseline). When omitted, any paid
  /// tier confirms — preserving the store-driven refresh behavior.
  void markPurchasePending({SubscriptionTier? targetTier}) {
    prepareSubscriptionCheckout()(targetTier);
  }

  void Function(SubscriptionTier?) prepareSubscriptionCheckout() {
    SubscriptionStatus? status;
    if (ref.read(subscriptionStatusProvider.exists)) {
      status = ref.read(subscriptionStatusProvider).valueOrNull;
    }
    UserProfile? profile;
    if (ref.read(authCtrlProvider.exists)) {
      final auth = ref.read(authCtrlProvider).valueOrNull;
      if (auth is AuthSignedIn) {
        profile = auth.profile;
      }
    }
    return (targetTier) {
      _pendingKind = PendingPurchaseKind.subscription;
      _pendingSubscriptionTargetTier = targetTier;
      _clearPackagePendingState();
      _pendingSubscriptionHasBaselineStatus = status != null;
      _pendingSubscriptionBaselineTier =
          status?.effectiveTier ?? profile?.subscriptionTier;
      _pendingSubscriptionBaselineExpireDate =
          status?.subscriptionExpireDate ?? profile?.subscriptionExpireDate;
      _pendingSubscriptionBaselineAutoRenew = status?.autoRenew;
      _subscriptionLastSample = null;
    };
  }

  void _clearSubscriptionPendingState() {
    _pendingSubscriptionTargetTier = null;
    _pendingSubscriptionBaselineTier = null;
    _pendingSubscriptionHasBaselineStatus = false;
    _pendingSubscriptionBaselineExpireDate = null;
    _pendingSubscriptionBaselineAutoRenew = null;
    _subscriptionLastSample = null;
  }

  /// Mark that the user just launched a credits-package checkout.
  ///
  /// [baselinePermanent] should be the wallet permanent balance *before*
  /// checkout so resume polling can detect the grant.
  void markPackagePurchasePending({
    required String? packageId,
    required int expectedCredits,
    int? baselinePermanent,
  }) {
    _pendingKind = PendingPurchaseKind.creditsPackage;
    _pendingPackageId = packageId;
    _packageExpectedCredits = expectedCredits;
    _packageBaselinePermanent = baselinePermanent;
    _packageLastSamplePermanent = null;
  }

  Future<void> reconcileAfterStorePurchase({
    required bool isSubscription,
  }) async {
    if (!isSubscription) {
      ref.invalidate(creditsSummaryProvider);
      await reconcile();
      return;
    }
    final wasFree = ref.read(currentTierProvider) == SubscriptionTier.free;
    var keepSuppression = false;
    if (wasFree) {
      _suppressUpgradeCelebration = true;
    }
    try {
      markPurchasePending();
      final confirmed = await reconcile(eager: true);
      if (confirmed == null) {
        ref.invalidate(subscriptionStatusProvider);
      }
      ref.invalidate(creditsSummaryProvider);
      keepSuppression =
          wasFree && ref.read(currentTierProvider) != SubscriptionTier.free;
    } finally {
      if (!keepSuppression) {
        _suppressUpgradeCelebration = false;
      }
    }
  }

  Future<TierResumeResult> reconcileOnResume({
    void Function(PendingPurchaseKind kind)? onVerifying,
  }) async {
    final pendingKind = _pendingKind;
    if (pendingKind == null) {
      await reconcile();
      return TierResumeResult.none;
    }
    final auth = ref.read(authCtrlProvider).valueOrNull;
    if (auth is! AuthSignedIn) {
      return TierResumeResult.none;
    }
    onVerifying?.call(pendingKind);
    final confirmed = await reconcile(eager: true);
    if (confirmed == null) {
      return TierResumeResult.none;
    }
    if (pendingKind == PendingPurchaseKind.creditsPackage) {
      return confirmed
          ? TierResumeResult.packageVerified
          : TierResumeResult.packageTimeout;
    }
    return confirmed
        ? TierResumeResult.none
        : TierResumeResult.subscriptionTimeout;
  }

  /// Refresh the tier from the server.
  ///
  /// When [eager] (app-initiated purchase just returned), poll until confirmed
  /// or [_eagerPollTimeout] elapses, then clears the pending flag. Otherwise a
  /// single fan-out refresh, debounced by [_reconcileDebounce].
  ///
  /// Returns:
  /// - `true` — non-eager refresh completed, or eager poll confirmed
  /// - `false` — eager poll timed out without confirmation
  /// - `null` — skipped (signed out, debounced, or another reconcile handled it)
  Future<bool?> reconcile({bool eager = false}) async {
    final auth = ref.read(authCtrlProvider).valueOrNull;
    if (auth is! AuthSignedIn) return null;

    if (_reconcileGate.inFlight) {
      if (!eager) {
        _log.fine('reconcile already in progress; skipping');
        return null;
      }
      final pending = _reconcileGate.pending;
      if (pending != null) {
        await pending.timeout(
          _eagerPollTimeout + const Duration(seconds: 5),
          onTimeout: () {},
        );
      }
      if (_reconcileGate.inFlight || _pendingKind == null) {
        _log.fine('eager reconcile skipped after wait (busy or already done)');
        return null;
      }
    }
    if (!eager) {
      final last = _lastReconciledAt;
      if (last != null && now().difference(last) < _reconcileDebounce) {
        _log.fine('reconcile debounced; skipping');
        return null;
      }
    }

    final epoch = _accountEpoch;
    bool? outcome;
    Object? failure;
    StackTrace? failureStack;
    await _reconcileGate.run(() async {
      try {
        if (eager) {
          final kind = _pendingKind;
          final confirmed = kind == PendingPurchaseKind.creditsPackage
              ? await _pollUntilPackageOrTimeout(epoch)
              : await _pollUntilPaidOrTimeout(epoch);
          if (epoch != _accountEpoch) {
            return;
          }
          _pendingKind = null;
          _clearSubscriptionPendingState();
          _clearPackagePendingState();
          outcome = confirmed;
        } else {
          await _refreshOnce();
          if (epoch != _accountEpoch) {
            return;
          }
          outcome = true;
        }
        _lastReconciledAt = now();
      } catch (e, st) {
        failure = e;
        failureStack = st;
      }
    }());
    if (failure != null) {
      Error.throwWithStackTrace(failure!, failureStack!);
    }
    return outcome;
  }

  void _clearPackagePendingState() {
    _pendingPackageId = null;
    _packageBaselinePermanent = null;
    _packageExpectedCredits = null;
    _packageLastSamplePermanent = null;
  }

  Analytics get _analytics => ref.read(analyticsProvider);

  Future<void> _refreshOnce() async {
    ref.invalidate(subscriptionStatusProvider);
    ref.invalidate(creditsSummaryProvider);
    await Future.wait([
      _guarded(
        'reconcile: status fetch failed',
        () => ref.read(subscriptionStatusProvider.future),
      ),
      _guarded(
        'reconcile: profile refresh failed',
        () => ref.read(authCtrlProvider.notifier).refreshProfile(),
      ),
      _guarded(
        'reconcile: credits summary fetch failed',
        () => ref.read(creditsSummaryProvider.future),
      ),
    ]);
  }

  Future<void> _guarded<T>(String label, Future<T> Function() operation) async {
    try {
      await operation();
    } catch (e, st) {
      _log.warning(label, e, st);
    }
  }

  Future<bool> _pollUntilPaidOrTimeout(int epoch) => _pollUntilConfirmed(
    epoch: epoch,
    probe: _pollPaidOnce,
    invalidateCurrent: () {
      ref.invalidate(subscriptionStatusProvider);
    },
    timeoutLog:
        'eager reconcile timed out before paid tier confirmed; '
        'background reconcile will retry',
  );

  Future<bool> _pollUntilConfirmed({
    required int epoch,
    required Future<bool> Function() probe,
    required void Function() invalidateCurrent,
    required String timeoutLog,
  }) async {
    final deadline = now().add(_eagerPollTimeout);
    while (epoch == _accountEpoch && now().isBefore(deadline)) {
      invalidateCurrent();
      final confirmed = await probe();
      if (epoch != _accountEpoch) return false;
      if (confirmed) return true;
      await Future<void>.delayed(_eagerPollInterval);
    }
    _log.info(timeoutLog);
    return false;
  }

  Future<bool> _pollPaidOnce() async {
    try {
      final status = await ref.read(subscriptionStatusProvider.future);
      if (!_isSubscriptionPurchaseConfirmed(status)) {
        return false;
      }
      await _guarded(
        'reconcile: profile refresh failed',
        () => ref.read(authCtrlProvider.notifier).refreshProfile(),
      );
      _analytics.capture(
        AnalyticsEvents.subscriptionPurchaseCompleted,
        properties: AnalyticsEvents.purchaseCompleted(
          tier: status.effectiveTier.name,
        ),
      );
      return true;
    } catch (e, st) {
      _log.warning('eager reconcile: status fetch failed', e, st);
    }
    return false;
  }

  bool _isSubscriptionPurchaseConfirmed(SubscriptionStatus status) {
    if (!status.isPaidTier) return false;
    final target = _pendingSubscriptionTargetTier;
    if (target == null) return true;
    if (status.effectiveTier != target) return false;
    final baseline = _pendingSubscriptionBaselineTier;
    if (baseline == null || baseline != target) return true;
    return _sameTierAdvanced(status);
  }

  bool _sameTierAdvanced(SubscriptionStatus status) {
    final hasStatusBaseline = _pendingSubscriptionHasBaselineStatus;
    final hasBaseline =
        hasStatusBaseline ||
        _pendingSubscriptionBaselineExpireDate != null ||
        _pendingSubscriptionBaselineAutoRenew != null;
    if (hasBaseline) {
      if (_expireDateAdvanced(
        _pendingSubscriptionBaselineExpireDate,
        status.subscriptionExpireDate,
      )) {
        return true;
      }
      if (hasStatusBaseline) {
        return _autoRenewAdvanced(
          _pendingSubscriptionBaselineAutoRenew,
          status.autoRenew,
        );
      }
      final previous = _subscriptionLastSample;
      _subscriptionLastSample = status;
      if (previous == null) return false;
      return _autoRenewAdvanced(previous.autoRenew, status.autoRenew);
    }
    final previous = _subscriptionLastSample;
    _subscriptionLastSample = status;
    if (previous == null) return false;
    return _expireDateAdvanced(
          previous.subscriptionExpireDate,
          status.subscriptionExpireDate,
        ) ||
        _autoRenewAdvanced(previous.autoRenew, status.autoRenew);
  }

  bool _expireDateAdvanced(String? before, String? after) {
    if (after == null || after == before) return false;
    if (before == null) return true;
    final beforeDate = DateTime.tryParse(before);
    final afterDate = DateTime.tryParse(after);
    if (beforeDate != null && afterDate != null) {
      return afterDate.isAfter(beforeDate);
    }
    return true;
  }

  bool _autoRenewAdvanced(AutoRenewBilling? before, AutoRenewBilling? after) {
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

  Future<bool> _pollUntilPackageOrTimeout(int epoch) => _pollUntilConfirmed(
    epoch: epoch,
    probe: _pollPackageOnce,
    invalidateCurrent: () {
      ref.invalidate(creditsSummaryProvider);
    },
    timeoutLog:
        'eager package reconcile timed out; background refresh will retry',
  );

  Future<bool> _pollPackageOnce() async {
    var confirmed = false;
    try {
      final summary = await ref.read(creditsSummaryProvider.future);
      final current = summary.permanentAvailable;
      final expected = _packageExpectedCredits ?? 0;
      final baseline = _packageBaselinePermanent;

      if (baseline != null) {
        final delta = current - baseline;
        confirmed = delta >= expected && delta > 0;
      } else {
        final previous = _packageLastSamplePermanent;
        _packageLastSamplePermanent = current;
        if (previous != null) {
          final delta = current - previous;
          confirmed = delta >= expected && delta > 0;
        }
      }
    } catch (e, st) {
      _log.warning('eager package reconcile: summary fetch failed', e, st);
    }
    if (confirmed) {
      _analytics.capture(
        AnalyticsEvents.creditsPackagePurchased,
        properties: AnalyticsEvents.creditsPurchased(
          packageId: _pendingPackageId ?? 'unknown',
        ),
      );
    }
    return confirmed;
  }
}
