import 'dart:async';

import 'package:enjoy_player/data/api/api_client.dart';
import 'package:enjoy_player/data/api/services/ai/credits_api.dart';
import 'package:enjoy_player/data/api/services/ai/ai_api_providers.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/application/account_session_provider.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/credits/application/credits_usage_provider.dart';
import 'package:enjoy_player/features/credits/domain/credits_usage_page.dart';
import 'package:enjoy_player/features/subscription/application/current_tier_provider.dart';
import 'package:enjoy_player/features/subscription/application/daily_credits_limit_provider.dart';
import 'package:enjoy_player/features/subscription/application/subscription_status_provider.dart';
import 'package:enjoy_player/features/subscription/data/subscription_repository.dart';
import 'package:enjoy_player/features/subscription/domain/subscription_status.dart';
import 'package:enjoy_player/data/api/services/subscription_api.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

ApiClient _dummyClient() => ApiClient(
  httpClient: _NoopClient(),
  getBaseUrl: () async => 'https://example.invalid',
  getAccessToken: () async => null,
);

class _NoopClient extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    throw UnsupportedError('Unexpected network call');
  }
}

class _CountingSubscriptionRepo extends SubscriptionRepository {
  _CountingSubscriptionRepo() : super(SubscriptionApi(_dummyClient()));
  int calls = 0;

  @override
  Future<SubscriptionStatus> getStatus() async {
    calls++;
    return const SubscriptionStatus(
      subscriptionActive: true,
      subscriptionTier: SubscriptionTier.pro,
    );
  }
}

class _CountingCreditsApi extends CreditsApi {
  _CountingCreditsApi() : super(_dummyClient());
  int calls = 0;

  @override
  Future<CreditsUsagePage> getUsages({
    String? startDate,
    String? endDate,
    String? serviceType,
    int limit = 20,
    int offset = 0,
  }) async {
    calls++;
    return const CreditsUsagePage(logs: [], hasMore: true);
  }
}

class _ControllableAuthCtrl extends AuthCtrl {
  _ControllableAuthCtrl(this._initial);
  final AuthState _initial;

  @override
  Future<AuthState> build() async => _initial;

  void setAuth(AuthState next) {
    state = AsyncData(next);
  }
}

class _SwitchableSubscriptionRepo extends SubscriptionRepository {
  _SwitchableSubscriptionRepo(this._handler)
    : super(SubscriptionApi(_dummyClient()));

  final Future<SubscriptionStatus> Function(int callIndex) _handler;
  int calls = 0;

  @override
  Future<SubscriptionStatus> getStatus() {
    calls++;
    return _handler(calls);
  }
}

class _MutableAccountSessionCtrl extends AccountSessionCtrl {
  _MutableAccountSessionCtrl(this._initial);
  final String? _initial;

  @override
  AccountSession build() => AccountSession(_initial);

  void setUserId(String? userId) {
    state = state.transition(userId);
  }
}

void main() {
  test(
    'subscriptionStatusProvider short-circuits to free without calling repo when signed out',
    () async {
      final repo = _CountingSubscriptionRepo();
      final sessionCtrl = _MutableAccountSessionCtrl(null);
      final container = ProviderContainer(
        overrides: [
          accountSessionCtrlProvider.overrideWith(() => sessionCtrl),
          subscriptionRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(container.dispose);

      final signedOut = await container.read(subscriptionStatusProvider.future);
      expect(signedOut.subscriptionActive, isFalse);
      expect(signedOut.effectiveTier, SubscriptionTier.free);
      expect(repo.calls, 0);

      sessionCtrl.setUserId('user-1');
      final signedIn = await container.read(subscriptionStatusProvider.future);
      expect(signedIn.effectiveTier, SubscriptionTier.pro);
      expect(repo.calls, 1);

      sessionCtrl.setUserId(null);
      final signedOutAgain = await container.read(
        subscriptionStatusProvider.future,
      );
      expect(signedOutAgain.subscriptionActive, isFalse);
      expect(signedOutAgain.effectiveTier, SubscriptionTier.free);
      expect(repo.calls, 1);
    },
  );

  test(
    'creditsUsagePageProvider short-circuits to empty page without calling API when signed out',
    () async {
      final api = _CountingCreditsApi();
      final sessionCtrl = _MutableAccountSessionCtrl(null);
      final container = ProviderContainer(
        overrides: [
          accountSessionCtrlProvider.overrideWith(() => sessionCtrl),
          creditsApiProvider.overrideWithValue(api),
        ],
      );
      addTearDown(container.dispose);

      final signedOut = await container.read(creditsUsagePageProvider.future);
      expect(signedOut.logs, isEmpty);
      expect(signedOut.hasMore, isFalse);
      expect(api.calls, 0);

      sessionCtrl.setUserId('user-1');
      final signedIn = await container.read(creditsUsagePageProvider.future);
      expect(signedIn.hasMore, isTrue);
      expect(api.calls, 1);

      sessionCtrl.setUserId(null);
      final signedOutAgain = await container.read(
        creditsUsagePageProvider.future,
      );
      expect(signedOutAgain.logs, isEmpty);
      expect(signedOutAgain.hasMore, isFalse);
      expect(api.calls, 1);
    },
  );

  test(
    'direct A (pro) -> B (free) switch never leaks A status, tier, or limit while pending or failed',
    () async {
      final pendingB = Completer<SubscriptionStatus>();
      final pendingBRefresh = Completer<SubscriptionStatus>();
      final repo = _SwitchableSubscriptionRepo((call) {
        if (call == 1) {
          return Future<SubscriptionStatus>.value(
            const SubscriptionStatus(
              subscriptionActive: true,
              subscriptionTier: SubscriptionTier.pro,
            ),
          );
        }
        if (call == 2) return pendingB.future;
        return pendingBRefresh.future;
      });
      final authCtrl = _ControllableAuthCtrl(
        const AuthSignedIn(
          profile: UserProfile(
            id: 'user-a',
            email: 'a@example.com',
            name: 'A',
            subscriptionTier: SubscriptionTier.pro,
          ),
        ),
      );
      final container = ProviderContainer(
        overrides: [
          authCtrlProvider.overrideWith(() => authCtrl),
          subscriptionRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      await container.read(subscriptionStatusProvider.future);
      container.listen(subscriptionStatusViewProvider, (_, _) {});
      expect(
        container.read(subscriptionStatusViewProvider).value?.effectiveTier,
        SubscriptionTier.pro,
      );
      expect(container.read(currentTierProvider), SubscriptionTier.pro);
      expect(
        container.read(dailyCreditsLimitProvider),
        dailyCreditsLimitForTier(SubscriptionTier.pro),
      );

      authCtrl.setAuth(
        const AuthSignedIn(
          profile: UserProfile(
            id: 'user-b',
            email: 'b@example.com',
            name: 'B',
            subscriptionTier: SubscriptionTier.free,
          ),
        ),
      );
      await Future<void>.delayed(Duration.zero);

      final whilePending = container.read(subscriptionStatusViewProvider);
      expect(whilePending.isLoading, isTrue);
      expect(whilePending.hasValue, isFalse);
      expect(container.read(currentTierProvider), SubscriptionTier.free);
      expect(
        container.read(dailyCreditsLimitProvider),
        dailyCreditsLimitForTier(SubscriptionTier.free),
      );

      pendingB.completeError(StateError('network down'));
      await Future<void>.delayed(Duration.zero);

      final whileError = container.read(subscriptionStatusViewProvider);
      expect(whileError.hasError, isTrue);
      expect(whileError.hasValue, isFalse);
      expect(container.read(currentTierProvider), SubscriptionTier.free);
      expect(
        container.read(dailyCreditsLimitProvider),
        dailyCreditsLimitForTier(SubscriptionTier.free),
      );
      expect(repo.calls, 2);

      container.invalidate(subscriptionStatusProvider);
      await Future<void>.delayed(Duration.zero);
      pendingBRefresh.complete(
        const SubscriptionStatus(
          subscriptionActive: false,
          subscriptionTier: SubscriptionTier.free,
        ),
      );
      await container.read(subscriptionStatusProvider.future);
      expect(
        container.read(subscriptionStatusViewProvider).value?.effectiveTier,
        SubscriptionTier.free,
      );

      container.invalidate(subscriptionStatusProvider);
      await Future<void>.delayed(Duration.zero);
      expect(
        container.read(subscriptionStatusViewProvider).value?.effectiveTier,
        SubscriptionTier.free,
      );
    },
  );
}
