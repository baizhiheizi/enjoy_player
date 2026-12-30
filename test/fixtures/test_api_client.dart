import 'package:enjoy_player/data/api/api_client.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const kTestUserProfile = UserProfile(
  id: 'u1',
  email: 'user@example.com',
  name: 'User',
);

const kTestSecondaryUserProfile = UserProfile(
  id: 'u2',
  email: 'other@example.com',
  name: 'Other',
);

/// Builds an offline-friendly [ApiClient] backed by [httpClient] or a failing
/// [MockClient], returning synthetic base URL and optional access token.
ApiClient createTestApiClient({
  http.Client? httpClient,
  String baseUrl = 'https://enjoy.test',
  String? accessToken,
}) => ApiClient(
  httpClient:
      httpClient ??
      MockClient(
        (request) async => throw StateError(
          'Unexpected HTTP ${request.method} ${request.url}',
        ),
      ),
  getBaseUrl: () async => baseUrl,
  getAccessToken: () async => accessToken,
);
