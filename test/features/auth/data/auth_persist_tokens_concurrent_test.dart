import 'dart:async';
import 'dart:convert';

import 'package:enjoy_player/data/api/api_client.dart';
import 'package:enjoy_player/data/api/secure_token_store.dart';
import 'package:enjoy_player/data/api/services/auth_api.dart';
import 'package:enjoy_player/data/api/services/direct_uploads_api.dart';
import 'package:enjoy_player/features/auth/data/auth_repository.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _GatedSecureTokenStore extends SecureTokenStore {
  _GatedSecureTokenStore() : super(const FlutterSecureStorage());

  final List<String> startedWrites = [];
  final List<Completer<void>> pending = [];
  final Map<String, String> values = {'refresh': 'old-refresh'};

  @override
  Future<String?> readRefreshToken() async => values['refresh'];

  Future<void> _gatedWrite(String key, String value) {
    startedWrites.add(key);
    final c = Completer<void>();
    pending.add(c);
    values[key] = value;
    return c.future;
  }

  @override
  Future<void> writeAccessToken(String token) => _gatedWrite('access', token);

  @override
  Future<void> writeRefreshToken(String token) => _gatedWrite('refresh', token);

  @override
  Future<void> writeTokenExpiresAt(String expiresAt) =>
      _gatedWrite('expiresAt', expiresAt);
}

void main() {
  test(
    'AuthRepository._persistTokens dispatches all three token writes concurrently',
    () async {
      final tokenStore = _GatedSecureTokenStore();
      final client = MockClient((req) async {
        if (req.url.path.endsWith('/refresh')) {
          return http.Response(
            jsonEncode({
              'accessToken': 'new-access',
              'refreshToken': 'new-refresh',
              'expiresIn': 3600,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('{}', 404);
      });
      final sharedClient = ApiClient(
        httpClient: client,
        getBaseUrl: () async => 'https://enjoy.test',
        getAccessToken: tokenStore.readAccessToken,
      );
      final repo = AuthRepository(
        authApi: AuthApi(authClient: sharedClient, userClient: sharedClient),
        directUploadsApi: DirectUploadsApi(sharedClient),
        tokenStore: tokenStore,
        getBaseUrl: () async => 'https://enjoy.test',
      );

      final refreshFuture = repo.refreshSession();
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      expect(
        tokenStore.startedWrites,
        containsAll(<String>['access', 'refresh', 'expiresAt']),
      );
      expect(tokenStore.pending.length, 3);

      for (final c in tokenStore.pending) {
        c.complete();
      }
      final ok = await refreshFuture;
      expect(ok, isTrue);
      expect(tokenStore.values['access'], 'new-access');
      expect(tokenStore.values['refresh'], 'new-refresh');
      expect(tokenStore.values['expiresAt'], isNotNull);
    },
  );
}
