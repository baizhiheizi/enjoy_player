import 'dart:async';

import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/credits/application/credits_summary_provider.dart';
import 'package:enjoy_player/features/credits/domain/credits_summary.dart';
import 'package:enjoy_player/features/subscription/application/credits_refresh_hooks.dart';
import 'package:enjoy_player/features/subscription/application/subscription_status_provider.dart';
import 'package:enjoy_player/features/subscription/application/tier_reconcile_provider.dart';
import 'package:enjoy_player/features/subscription/domain/subscription_status.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _SignedInAuth extends AuthCtrl {
  @override
  Future<AuthState> build() async => const AuthSignedIn(
    profile: UserProfile(
      id: 'u1',
      email: 'u1@example.com',
      name: 'User',
      subscriptionTier: SubscriptionTier.free,
    ),
  );

  @override
  Future<void> refreshProfile() async {}
}

void main() {
  test(
    'eager reconcile wakes immediately via Completer without 50ms polling wait',
    () {
      fakeAsync((async) {
        final statusCompleter = Completer<SubscriptionStatus>();
        var statusCalls = 0;

        final container = ProviderContainer(
          overrides: [
            authCtrlProvider.overrideWith(_SignedInAuth.new),
            subscriptionStatusProvider.overrideWith((ref) {
              statusCalls++;
              if (statusCalls == 1) return statusCompleter.future;
              return Future.value(
                const SubscriptionStatus(
                  subscriptionActive: true,
                  subscriptionTier: SubscriptionTier.pro,
                ),
              );
            }),
            creditsSummaryProvider.overrideWith(
              (ref) async => const CreditsSummary(
                tier: 'free',
                dailyUsed: 0,
                dailyLimit: 1000,
                dailyRemaining: 1000,
                permanentAvailable: 0,
                resetAt: 0,
              ),
            ),
            creditsWalletHookProvider.overrideWith(
              (ref) => (
                invalidateSummary: () => ref.invalidate(creditsSummaryProvider),
                fetchPermanentAvailable: () async =>
                    (await ref.read(creditsSummaryProvider.future))
                        .permanentAvailable,
                invalidatePackages: () {},
              ),
            ),
          ],
        );
        addTearDown(container.dispose);

        unawaited(container.read(authCtrlProvider.future));
        async.flushMicrotasks();
        final ctrl = container.read(tierReconcileCtrlProvider.notifier);
        ctrl.markPurchasePending();

        var firstDone = false;
        unawaited(ctrl.reconcile().then((_) => firstDone = true));
        async.flushMicrotasks();
        expect(firstDone, isFalse);

        var eagerDone = false;
        unawaited(ctrl.reconcile(eager: true).then((_) => eagerDone = true));
        async.flushMicrotasks();
        expect(eagerDone, isFalse);

        statusCompleter.complete(
          const SubscriptionStatus(
            subscriptionActive: true,
            subscriptionTier: SubscriptionTier.free,
          ),
        );
        async.flushMicrotasks();
        expect(firstDone, isTrue);
        expect(eagerDone, isTrue);
      });
    },
  );
}
