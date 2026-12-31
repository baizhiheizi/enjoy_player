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
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/application/account_session_provider.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/subscription/application/credits_refresh_hooks.dart';
import 'package:enjoy_player/features/subscription/application/current_tier_provider.dart';
import 'package:enjoy_player/features/subscription/application/subscription_status_provider.dart';
import 'package:enjoy_player/features/subscription/domain/subscription_status.dart';
import 'package:enjoy_player/features/subscription/domain/tier_purchase_confirmation.dart';

export 'package:enjoy_player/features/subscription/domain/tier_purchase_confirmation.dart'
    show PendingPurchaseKind, TierResumeResult;

part 'tier_reconcile_provider.g.dart';

final Logger _log = logNamed('subscription.reconcile');

/// Minimum gap between non-eager reconciles to avoid hammering the API on
/// rapid background/foreground toggles (e.g. battery saver).
const _reconcileDebounce = Duration(seconds: 30);

/// Eager-poll cadence and budget after an app-initiated purchase.
const _eagerPollInterval = Duration(seconds: 3);
const _eagerPollTimeout = Duration(seconds: 30);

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
  final TierPurchaseConfirmationTracker _pending =
      TierPurchaseConfirmationTracker();
  bool _suppressUpgradeCelebration = false;

  @visibleForTesting
  DateTime Function() now = DateTime.now;

  @override
  void build() {
    ref.listen(accountSessionCtrlProvider, (previous, next) {
      if (previous?.userId != null || next.userId == null) {
        _resetAccountScopedState();
      }
    });
  }

  void _resetAccountScopedState() {
    _pending.clear();
    _lastReconciledAt = null;
    _suppressUpgradeCelebration = false;
  }

  bool consumeUpgradeCelebrationSuppression() {
    if (!_suppressUpgradeCelebration) return false;
    _suppressUpgradeCelebration = false;
    return true;
  }

  /// Whether an app-initiated purchase is awaiting confirmation.
  bool get hasPendingPurchase => _pending.hasPendingPurchase;

  bool get hasPendingSubscriptionPurchase =>
      _pending.hasPendingSubscriptionPurchase;

  bool get hasPendingPackagePurchase => _pending.hasPendingPackagePurchase;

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
      status = ref.read(subscriptionStatusViewProvider).value;
    }
    UserProfile? profile;
    if (ref.read(authCtrlProvider.exists)) {
      final auth = ref.read(authCtrlProvider).value;
      if (auth is AuthSignedIn) {
        profile = auth.profile;
      }
    }
    return (targetTier) {
      _pending.markSubscriptionPending(
        targetTier: targetTier,
        baselineStatus: status,
        fallbackTier: profile?.subscriptionTier,
        fallbackExpireDate: profile?.subscriptionExpireDate,
      );
    };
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
    _pending.markPackagePending(
      packageId: packageId,
      expectedCredits: expectedCredits,
      baselinePermanent: baselinePermanent,
    );
  }

  Future<void> reconcileAfterStorePurchase({
    required bool isSubscription,
  }) async {
    if (!isSubscription) {
      ref.read(creditsWalletHookProvider)?.invalidateSummary();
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
      if (!ref.mounted) return;
      if (confirmed == null) {
        ref.invalidate(subscriptionStatusProvider);
      }
      ref.read(creditsWalletHookProvider)?.invalidateSummary();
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
    final pendingKind = _pending.pendingKind;
    if (pendingKind == null) {
      await reconcile();
      return TierResumeResult.none;
    }
    final auth = ref.read(authCtrlProvider).value;
    if (auth is! AuthSignedIn) {
      return TierResumeResult.none;
    }
    onVerifying?.call(pendingKind);
    final confirmed = await reconcile(eager: true);
    if (!ref.mounted) return TierResumeResult.none;
    return resolveTierResumeResult(
      pendingKind: pendingKind,
      confirmed: confirmed,
    );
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
    final auth = ref.read(authCtrlProvider).value;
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
      if (!ref.mounted ||
          _reconcileGate.inFlight ||
          !_pending.hasPendingPurchase) {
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
          final kind = _pending.pendingKind;
          final confirmed = kind == PendingPurchaseKind.creditsPackage
              ? await _pollUntilPackageOrTimeout(epoch)
              : await _pollUntilPaidOrTimeout(epoch);
          if (!ref.mounted || epoch != _accountEpoch) {
            return;
          }
          _pending.clear();
          outcome = confirmed;
        } else {
          await _refreshOnce();
          if (!ref.mounted || epoch != _accountEpoch) {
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

  Analytics get _analytics => ref.read(analyticsProvider);

  Future<void> _refreshOnce() async {
    final creditsHook = ref.read(creditsWalletHookProvider);
    ref.invalidate(subscriptionStatusProvider);
    creditsHook?.invalidateSummary();
    await Future.wait([
      _guarded(
        'reconcile: status fetch failed',
        () => ref.read(subscriptionStatusProvider.future),
      ),
      _guarded(
        'reconcile: profile refresh failed',
        () => ref.read(authCtrlProvider.notifier).refreshProfile(),
      ),
      if (creditsHook != null)
        _guarded(
          'reconcile: credits summary fetch failed',
          creditsHook.fetchPermanentAvailable,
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
    while (ref.mounted && epoch == _accountEpoch && now().isBefore(deadline)) {
      invalidateCurrent();
      final confirmed = await probe();
      if (!ref.mounted || epoch != _accountEpoch) return false;
      if (confirmed) return true;
      await Future<void>.delayed(_eagerPollInterval);
    }
    _log.info(timeoutLog);
    return false;
  }

  Future<bool> _pollPaidOnce() async {
    try {
      final status = await ref.read(subscriptionStatusProvider.future);
      if (!ref.mounted) return false;
      if (!_pending.confirmSubscriptionStatus(status)) {
        return false;
      }
      await _guarded(
        'reconcile: profile refresh failed',
        () => ref.read(authCtrlProvider.notifier).refreshProfile(),
      );
      if (!ref.mounted) return false;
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

  Future<bool> _pollUntilPackageOrTimeout(int epoch) => _pollUntilConfirmed(
    epoch: epoch,
    probe: _pollPackageOnce,
    invalidateCurrent: () {
      ref.read(creditsWalletHookProvider)?.invalidateSummary();
    },
    timeoutLog:
        'eager package reconcile timed out; background refresh will retry',
  );

  Future<bool> _pollPackageOnce() async {
    final creditsHook = ref.read(creditsWalletHookProvider);
    if (creditsHook == null) return false;
    var confirmed = false;
    try {
      final permanent = await creditsHook.fetchPermanentAvailable();
      if (!ref.mounted) return false;
      confirmed = _pending.confirmPackageBalance(permanent);
    } catch (e, st) {
      _log.warning('eager package reconcile: summary fetch failed', e, st);
    }
    if (confirmed) {
      _analytics.capture(
        AnalyticsEvents.creditsPackagePurchased,
        properties: AnalyticsEvents.creditsPurchased(
          packageId: _pending.pendingPackageId ?? 'unknown',
        ),
      );
    }
    return confirmed;
  }
}
