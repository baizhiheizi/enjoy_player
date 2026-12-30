import 'package:enjoy_player/data/api/api_client.dart';
import 'package:enjoy_player/data/api/services/ai/credits_api.dart';
import 'package:enjoy_player/data/api/services/ai/ai_api_providers.dart';
import 'package:enjoy_player/features/auth/application/account_session_provider.dart';
import 'package:enjoy_player/features/credits/application/credits_usage_provider.dart';
import 'package:enjoy_player/features/credits/domain/credits_usage_page.dart';
import 'package:enjoy_player/features/subscription/application/subscription_status_provider.dart';
import 'package:enjoy_player/features/subscription/data/subscription_repository.dart';
import 'package:enjoy_player/features/subscription/domain/subscription_status.dart';
import 'package:enjoy_player/features/subscription/domain/subscription_tier.dart';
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
}
