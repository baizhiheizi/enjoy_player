import 'package:enjoy_player/data/api/api_client.dart';
import 'package:enjoy_player/data/api/services/ai/ai_api_providers.dart';
import 'package:enjoy_player/data/api/services/ai/azure_token_api.dart';
import 'package:enjoy_player/features/auth/application/account_session_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

class _NoopClient extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    throw UnsupportedError('Unexpected network call');
  }
}

class _CountingAzureTokenApi extends AzureTokenApi {
  _CountingAzureTokenApi()
    : super(
        ApiClient(
          httpClient: _NoopClient(),
          getBaseUrl: () async => 'https://example.invalid',
          getAccessToken: () async => null,
        ),
      );

  int calls = 0;

  @override
  Future<JsonMap> generateToken({Map<String, dynamic>? usage}) async {
    calls++;
    return <String, dynamic>{'token': 'tok-$calls', 'region': 'eastus'};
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
    'azureTokenCacheProvider rebuilds and clears cache on account switch and dispose',
    () async {
      final api = _CountingAzureTokenApi();
      final sessionCtrl = _MutableAccountSessionCtrl('user-a');
      final container = ProviderContainer(
        overrides: [
          accountSessionCtrlProvider.overrideWith(() => sessionCtrl),
          azureTokenApiProvider.overrideWithValue(api),
        ],
      );

      final cacheA = container.read(azureTokenCacheProvider);
      final tokenA1 = await cacheA.getToken(purpose: 'tts', textLength: 5);
      final tokenA2 = await cacheA.getToken(purpose: 'tts', textLength: 5);
      expect(tokenA1.token, 'tok-1');
      expect(tokenA2.token, 'tok-1');
      expect(api.calls, 1);

      sessionCtrl.setUserId('user-b');
      final cacheB = container.read(azureTokenCacheProvider);
      expect(identical(cacheA, cacheB), isFalse);

      final refetchedA = await cacheA.getToken(purpose: 'tts', textLength: 5);
      expect(refetchedA.token, 'tok-2');
      expect(api.calls, 2);

      final tokenB = await cacheB.getToken(purpose: 'tts', textLength: 5);
      expect(tokenB.token, 'tok-3');
      expect(api.calls, 3);

      container.dispose();
      final afterDispose = await cacheB.getToken(purpose: 'tts', textLength: 5);
      expect(afterDispose.token, 'tok-4');
      expect(api.calls, 4);
    },
  );
}
