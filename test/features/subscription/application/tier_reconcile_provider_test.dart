import 'dart:async';

import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/credits/application/credits_summary_provider.dart';
import 'package:enjoy_player/features/credits/domain/credits_summary.dart';
import 'package:enjoy_player/features/subscription/application/current_tier_provider.dart';
import 'package:enjoy_player/features/subscription/application/subscription_status_provider.dart';
import 'package:enjoy_player/features/subscription/application/tier_reconcile_provider.dart';
import 'package:enjoy_player/features/subscription/domain/subscription_status.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _freeProfile = UserProfile(
  id: 'u1',
  email: 'a@b.com',
  name: 'Free',
  subscriptionTier: SubscriptionTier.free,
);
const _proStatus = SubscriptionStatus(
  subscriptionActive: true,
  subscriptionTier: SubscriptionTier.pro,
);
const _liteStatus = SubscriptionStatus(
  subscriptionActive: true,
  subscriptionTier: SubscriptionTier.lite,
);
const _freeStatus = SubscriptionStatus(
  subscriptionActive: true,
  subscriptionTier: SubscriptionTier.free,
);

CreditsSummary _summary({required int permanent}) => CreditsSummary(
  tier: 'free',
  dailyUsed: 0,
  dailyLimit: 1000,
  dailyRemaining: 1000,
  permanentAvailable: permanent,
  resetAt: 0,
);

/// Signed-in auth whose [AuthCtrl.refreshProfile] is a no-op recording stub,
/// so reconcile can be exercised without a real network/repository.
class _RecordingAuthCtrl extends AuthCtrl {
  int refreshCalls = 0;

  @override
  Future<AuthState> build() async => const AuthSignedIn(profile: _freeProfile);

  @override
  Future<void> refreshProfile() async {
    refreshCalls++;
  }
}

class _SignedOutAuthCtrl extends AuthCtrl {
  @override
  Future<AuthState> build() async => const AuthSignedOut();
}

class _SwitchableAuthCtrl extends AuthCtrl {
  _SwitchableAuthCtrl(this._current);
  AuthState _current;
  int refreshCalls = 0;

  @override
  Future<AuthState> build() async => _current;

  void setAuth(AuthState next) {
    _current = next;
    state = AsyncData(next);
  }

  @override
  Future<void> refreshProfile() async {
    refreshCalls++;
  }
}

void main() {
  test(
    'account listeners ignore profile refresh and reject stale work after A-B-A',
    () async {
      const initial = AuthSignedIn(profile: _freeProfile);
      final auth = _SwitchableAuthCtrl(initial);
      final container = ProviderContainer(
        overrides: [authCtrlProvider.overrideWith(() => auth)],
      );
      addTearDown(container.dispose);
      await container.read(authCtrlProvider.future);
      container.read(tierReconcileCtrlProvider);
      final observed = <String?>[];
      container.listen(
        accountSessionCtrlProvider,
        (_, next) => observed.add(next.userId),
      );
      final first = container.read(accountSessionCtrlProvider);
      auth.setAuth(initial);
      auth.setAuth(
        const AuthSignedIn(
          profile: UserProfile(
            id: 'u2',
            email: 'u2@test.com',
            name: 'B',
            subscriptionTier: SubscriptionTier.free,
          ),
        ),
      );
      auth.setAuth(initial);
      await first.ended;
      expect(first.isCurrent, isFalse);
      expect(observed, ['u2', 'u1']);
      expect(container.read(accountSessionCtrlProvider).epoch, first.epoch + 2);
    },
  );

  TestWidgetsFlutterBinding.ensureInitialized();

  test('reconcile is a no-op when signed out (status never fetched)', () async {
    var statusCalls = 0;
    final container = ProviderContainer(
      overrides: [
        authCtrlProvider.overrideWith(_SignedOutAuthCtrl.new),
        subscriptionStatusProvider.overrideWith((ref) async {
          statusCalls++;
          return _proStatus;
        }),
      ],
    );
    addTearDown(container.dispose);
    await container.read(authCtrlProvider.future);

    await container.read(tierReconcileCtrlProvider.notifier).reconcile();

    expect(statusCalls, 0);
  });

  test(
    'non-eager reconcile refreshes profile + status + credits when signed in',
    () async {
      var statusCalls = 0;
      var summaryCalls = 0;
      final container = ProviderContainer(
        overrides: [
          authCtrlProvider.overrideWith(_RecordingAuthCtrl.new),
          subscriptionStatusProvider.overrideWith((ref) async {
            statusCalls++;
            return _proStatus;
          }),
          creditsSummaryProvider.overrideWith((ref) async {
            summaryCalls++;
            return _summary(permanent: 0);
          }),
        ],
      );
      addTearDown(container.dispose);
      await container.read(authCtrlProvider.future);
      final authNotifier =
          container.read(authCtrlProvider.notifier) as _RecordingAuthCtrl;

      final result = await container
          .read(tierReconcileCtrlProvider.notifier)
          .reconcile();

      expect(result, isTrue);
      expect(authNotifier.refreshCalls, 1);
      expect(statusCalls, greaterThanOrEqualTo(1));
      expect(summaryCalls, greaterThanOrEqualTo(1));
    },
  );

  test('non-eager reconcile debounces rapid re-runs', () async {
    final container = ProviderContainer(
      overrides: [
        authCtrlProvider.overrideWith(_RecordingAuthCtrl.new),
        subscriptionStatusProvider.overrideWith((ref) async => _proStatus),
        creditsSummaryProvider.overrideWith(
          (ref) async => _summary(permanent: 0),
        ),
      ],
    );
    addTearDown(container.dispose);
    await container.read(authCtrlProvider.future);
    final authNotifier =
        container.read(authCtrlProvider.notifier) as _RecordingAuthCtrl;
    final notifier = container.read(tierReconcileCtrlProvider.notifier);

    expect(await notifier.reconcile(), isTrue);
    expect(await notifier.reconcile(), isNull);

    expect(authNotifier.refreshCalls, 1);
  });

  test('markPurchasePending toggles hasPendingPurchase', () {
    final container = ProviderContainer(
      overrides: [
        authCtrlProvider.overrideWith(_RecordingAuthCtrl.new),
        subscriptionStatusProvider.overrideWith((ref) async => _proStatus),
      ],
    );
    addTearDown(container.dispose);
    final notifier = container.read(tierReconcileCtrlProvider.notifier);

    expect(notifier.hasPendingPurchase, isFalse);
    notifier.markPurchasePending();
    expect(notifier.hasPendingPurchase, isTrue);
  });

  test(
    'eager reconcile polls until paid and clears the pending flag',
    () async {
      var statusCalls = 0;
      final container = ProviderContainer(
        overrides: [
          authCtrlProvider.overrideWith(_RecordingAuthCtrl.new),
          subscriptionStatusProvider.overrideWith((ref) async {
            statusCalls++;
            return statusCalls >= 2 ? _proStatus : _freeStatus;
          }),
          creditsSummaryProvider.overrideWith(
            (ref) async => _summary(permanent: 0),
          ),
        ],
      );
      addTearDown(container.dispose);
      await container.read(authCtrlProvider.future);
      final authNotifier =
          container.read(authCtrlProvider.notifier) as _RecordingAuthCtrl;
      final notifier = container.read(tierReconcileCtrlProvider.notifier);

      notifier.markPurchasePending();
      expect(await notifier.reconcile(eager: true), isTrue);

      expect(container.read(currentTierProvider), SubscriptionTier.pro);
      expect(authNotifier.refreshCalls, greaterThanOrEqualTo(1));
      expect(notifier.hasPendingPurchase, isFalse);
    },
  );

  test('eager reconcile also confirms Lite as a paid tier', () async {
    var statusCalls = 0;
    final container = ProviderContainer(
      overrides: [
        authCtrlProvider.overrideWith(_RecordingAuthCtrl.new),
        subscriptionStatusProvider.overrideWith((ref) async {
          statusCalls++;
          return statusCalls >= 2 ? _liteStatus : _freeStatus;
        }),
        creditsSummaryProvider.overrideWith(
          (ref) async => _summary(permanent: 0),
        ),
      ],
    );
    addTearDown(container.dispose);
    await container.read(authCtrlProvider.future);
    final notifier = container.read(tierReconcileCtrlProvider.notifier);

    notifier.markPurchasePending();
    expect(await notifier.reconcile(eager: true), isTrue);

    expect(container.read(currentTierProvider), SubscriptionTier.lite);
    expect(notifier.hasPendingPurchase, isFalse);
  });

  test('eager package reconcile confirms from pre-checkout baseline', () async {
    var summaryCalls = 0;
    final container = ProviderContainer(
      overrides: [
        authCtrlProvider.overrideWith(_RecordingAuthCtrl.new),
        subscriptionStatusProvider.overrideWith((ref) async => _freeStatus),
        creditsSummaryProvider.overrideWith((ref) async {
          summaryCalls++;
          return _summary(permanent: summaryCalls >= 1 ? 300 : 100);
        }),
      ],
    );
    addTearDown(container.dispose);
    await container.read(authCtrlProvider.future);
    final notifier = container.read(tierReconcileCtrlProvider.notifier);

    notifier.markPackagePurchasePending(
      packageId: 'pkg-test',
      expectedCredits: 200,
      baselinePermanent: 100,
    );
    expect(await notifier.reconcile(eager: true), isTrue);
    expect(notifier.hasPendingPackagePurchase, isFalse);
  });

  test(
    'eager package reconcile without baseline uses consecutive growth only',
    () async {
      var summaryCalls = 0;
      final container = ProviderContainer(
        overrides: [
          authCtrlProvider.overrideWith(_RecordingAuthCtrl.new),
          subscriptionStatusProvider.overrideWith((ref) async => _freeStatus),
          creditsSummaryProvider.overrideWith((ref) async {
            summaryCalls++;
            return _summary(permanent: summaryCalls >= 2 ? 300 : 100);
          }),
        ],
      );
      addTearDown(container.dispose);
      await container.read(authCtrlProvider.future);
      final notifier = container.read(tierReconcileCtrlProvider.notifier);

      notifier.markPackagePurchasePending(
        packageId: 'pkg-test',
        expectedCredits: 200,
        baselinePermanent: null,
      );
      expect(await notifier.reconcile(eager: true), isTrue);
    },
  );

  test(
    'concurrent non-eager reconcile returns null instead of false',
    () async {
      final started = <Completer<CreditsSummary>>[];
      final container = ProviderContainer(
        overrides: [
          authCtrlProvider.overrideWith(_RecordingAuthCtrl.new),
          subscriptionStatusProvider.overrideWith((ref) async => _proStatus),
          creditsSummaryProvider.overrideWith((ref) {
            final c = Completer<CreditsSummary>();
            started.add(c);
            return c.future;
          }),
        ],
      );
      addTearDown(container.dispose);
      await container.read(authCtrlProvider.future);
      final notifier = container.read(tierReconcileCtrlProvider.notifier);

      final first = notifier.reconcile();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(started, isNotEmpty);

      final second = await notifier.reconcile();
      expect(second, isNull);

      started.first.complete(_summary(permanent: 0));
      expect(await first, isTrue);
    },
  );

  test(
    'auth switch and sign-out reset pending purchase state and debounce window',
    () async {
      final authCtrl = _SwitchableAuthCtrl(
        const AuthSignedIn(profile: _freeProfile),
      );
      const profileU2 = UserProfile(
        id: 'u2',
        email: 'u2@b.com',
        name: 'User 2',
        subscriptionTier: SubscriptionTier.free,
      );
      final container = ProviderContainer(
        overrides: [
          authCtrlProvider.overrideWith(() => authCtrl),
          subscriptionStatusProvider.overrideWith((ref) async => _freeStatus),
          creditsSummaryProvider.overrideWith(
            (ref) async => _summary(permanent: 0),
          ),
        ],
      );
      addTearDown(container.dispose);
      await container.read(authCtrlProvider.future);

      final notifier = container.read(tierReconcileCtrlProvider.notifier);
      notifier.markPackagePurchasePending(
        packageId: 'pkg-u1',
        expectedCredits: 200,
        baselinePermanent: 100,
      );
      expect(notifier.hasPendingPackagePurchase, isTrue);
      expect(await notifier.reconcile(), isTrue);
      expect(await notifier.reconcile(), isNull);
      expect(authCtrl.refreshCalls, 1);

      authCtrl.setAuth(const AuthSignedIn(profile: profileU2));
      await Future<void>.delayed(Duration.zero);

      expect(notifier.hasPendingPurchase, isFalse);
      expect(notifier.hasPendingPackagePurchase, isFalse);
      expect(await notifier.reconcile(), isTrue);
      expect(authCtrl.refreshCalls, 2);

      notifier.markPurchasePending();
      expect(notifier.hasPendingSubscriptionPurchase, isTrue);
      authCtrl.setAuth(const AuthSignedOut());
      await Future<void>.delayed(Duration.zero);

      expect(notifier.hasPendingPurchase, isFalse);
      expect(notifier.hasPendingSubscriptionPurchase, isFalse);
    },
  );

  test(
    'reconcileAfterStorePurchase handles subscription upgrade and consumable refresh',
    () async {
      var statusCalls = 0;
      var summaryCalls = 0;
      final container = ProviderContainer(
        overrides: [
          authCtrlProvider.overrideWith(_RecordingAuthCtrl.new),
          subscriptionStatusProvider.overrideWith((ref) async {
            statusCalls++;
            return statusCalls >= 2 ? _proStatus : _freeStatus;
          }),
          creditsSummaryProvider.overrideWith((ref) async {
            summaryCalls++;
            return _summary(permanent: 0);
          }),
        ],
      );
      addTearDown(container.dispose);
      await container.read(authCtrlProvider.future);
      await container.read(subscriptionStatusProvider.future);
      await container.read(creditsSummaryProvider.future);
      final notifier = container.read(tierReconcileCtrlProvider.notifier);

      await notifier.reconcileAfterStorePurchase(isSubscription: true);
      await container.read(creditsSummaryProvider.future);

      expect(container.read(currentTierProvider), SubscriptionTier.pro);
      expect(notifier.consumeUpgradeCelebrationSuppression(), isTrue);
      expect(notifier.consumeUpgradeCelebrationSuppression(), isFalse);
      expect(summaryCalls, greaterThanOrEqualTo(2));

      final beforeConsumableSummary = summaryCalls;
      await notifier.reconcileAfterStorePurchase(isSubscription: false);
      await container.read(creditsSummaryProvider.future);
      expect(summaryCalls, greaterThan(beforeConsumableSummary));
    },
  );

  test(
    'reconcileOnResume dispatches none, packageVerified, packageTimeout, and subscriptionTimeout',
    () {
      fakeAsync((async) {
        var summaryPermanent = 100;
        final container = ProviderContainer(
          overrides: [
            authCtrlProvider.overrideWith(_RecordingAuthCtrl.new),
            subscriptionStatusProvider.overrideWith((ref) async => _freeStatus),
            creditsSummaryProvider.overrideWith(
              (ref) async => _summary(permanent: summaryPermanent),
            ),
          ],
        );
        addTearDown(container.dispose);

        unawaited(container.read(authCtrlProvider.future));
        async.flushMicrotasks();
        final notifier = container.read(tierReconcileCtrlProvider.notifier);
        notifier.now = () => async.getClock(DateTime(2026)).now();

        TierResumeResult? noneResult;
        PendingPurchaseKind? notifiedKind;
        unawaited(
          notifier
              .reconcileOnResume(onVerifying: (kind) => notifiedKind = kind)
              .then((r) => noneResult = r),
        );
        async.flushMicrotasks();
        expect(noneResult, TierResumeResult.none);
        expect(notifiedKind, isNull);

        summaryPermanent = 300;
        notifier.markPackagePurchasePending(
          packageId: 'pkg-1',
          expectedCredits: 200,
          baselinePermanent: 100,
        );
        TierResumeResult? pkgVerified;
        unawaited(
          notifier
              .reconcileOnResume(onVerifying: (kind) => notifiedKind = kind)
              .then((r) => pkgVerified = r),
        );
        async.flushMicrotasks();
        expect(notifiedKind, PendingPurchaseKind.creditsPackage);
        expect(pkgVerified, TierResumeResult.packageVerified);

        notifier.markPackagePurchasePending(
          packageId: 'pkg-2',
          expectedCredits: 200,
          baselinePermanent: 300,
        );
        TierResumeResult? pkgTimeout;
        unawaited(
          notifier
              .reconcileOnResume(onVerifying: (kind) => notifiedKind = kind)
              .then((r) => pkgTimeout = r),
        );
        async.elapse(const Duration(seconds: 35));
        expect(pkgTimeout, TierResumeResult.packageTimeout);

        notifier.markPurchasePending();
        TierResumeResult? subTimeout;
        unawaited(
          notifier
              .reconcileOnResume(onVerifying: (kind) => notifiedKind = kind)
              .then((r) => subTimeout = r),
        );
        async.flushMicrotasks();
        expect(notifiedKind, PendingPurchaseKind.subscription);
        async.elapse(const Duration(seconds: 35));
        expect(subTimeout, TierResumeResult.subscriptionTimeout);
      });
    },
  );
}
