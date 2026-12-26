import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/data/api/api_client.dart';
import 'package:enjoy_player/data/api/secure_token_store.dart';
import 'package:enjoy_player/data/api/services/auth_api.dart';
import 'package:enjoy_player/data/api/services/direct_uploads_api.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/application/auth_repository_provider.dart';
import 'package:enjoy_player/features/auth/data/auth_repository.dart';
import 'package:enjoy_player/features/auth/data/google_sign_in_service.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;

import '../../helpers/temp_dir_cleanup.dart';

const _signedInProfile = UserProfile(
  id: 'user-42',
  email: 'reader@example.com',
  name: 'Reader',
);

ApiClient _buildClient(
  http.Client httpClient,
  Future<String?> Function() token,
) {
  return ApiClient(
    httpClient: httpClient,
    getBaseUrl: () async => 'https://enjoy.bot',
    getAccessToken: token,
  );
}

class _FakeAuthRepository extends AuthRepository {
  _FakeAuthRepository({this.deleteError, this.deleteCompleter})
    : super(
        authApi: () {
          final c = _buildClient(http.Client(), () async => 'access-1');
          return AuthApi(authClient: c, userClient: c);
        }(),
        directUploadsApi: DirectUploadsApi(
          _buildClient(http.Client(), () async => 'access-1'),
        ),
        tokenStore: SecureTokenStore(const FlutterSecureStorage()),
        getBaseUrl: () async => 'https://enjoy.bot',
      );

  final Object? deleteError;
  final Completer<void>? deleteCompleter;
  int deleteCalls = 0;

  @override
  Future<AuthState> loadInitialAuthState() async =>
      const AuthSignedIn(profile: _signedInProfile);

  @override
  Future<void> deleteAccount() async {
    deleteCalls++;
    if (deleteCompleter != null) {
      await deleteCompleter!.future;
    }
    if (deleteError != null) {
      throw deleteError!;
    }
  }

  @override
  Future<void> clearSession() async {}
}

class _RecordingGoogleSignInService extends GoogleSignInService {
  _RecordingGoogleSignInService({this.shouldThrow = false});

  final bool shouldThrow;
  int signOutCalls = 0;

  @override
  Future<void> signOut() async {
    signOutCalls++;
    if (shouldThrow) {
      throw StateError('google sign-out unavailable');
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SecureTokenStore tokenStore;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    tokenStore = SecureTokenStore(const FlutterSecureStorage());
    await tokenStore.writeAccessToken('access-1');
    await tokenStore.writeRefreshToken('refresh-1');
    await tokenStore.writeCachedProfileJson(
      jsonEncode(_signedInProfile.toJson()),
    );
  });

  AuthRepository buildRepo(http.Client httpClient) {
    final client = _buildClient(httpClient, tokenStore.readAccessToken);
    return AuthRepository(
      authApi: AuthApi(authClient: client, userClient: client),
      directUploadsApi: DirectUploadsApi(client),
      tokenStore: tokenStore,
      getBaseUrl: () async => 'https://enjoy.bot',
    );
  }

  group('AuthApi.deleteProfile', () {
    test('sends DELETE /api/v1/profile with bearer auth', () async {
      String? method;
      String? path;
      String? authorization;
      final client = _buildClient(
        MockClient((request) async {
          method = request.method;
          path = request.url.path;
          authorization = request.headers['authorization'];
          return http.Response(
            '{"deleted":true}',
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
        () async => 'jwt-token',
      );
      final api = AuthApi(authClient: client, userClient: client);

      final response = await api.deleteProfile();

      expect(method, 'DELETE');
      expect(path, '/api/v1/profile');
      expect(authorization, 'Bearer jwt-token');
      expect(response['deleted'], isTrue);
    });
  });

  group('AuthRepository.deleteAccount', () {
    test('clears tokens and cached profile after 200 OK', () async {
      final repo = buildRepo(
        MockClient(
          (_) async => http.Response(
            '{"deleted":true}',
            200,
            headers: {'content-type': 'application/json'},
          ),
        ),
      );

      await repo.deleteAccount();

      expect(await tokenStore.readAccessToken(), isNull);
      expect(await tokenStore.readRefreshToken(), isNull);
      expect(await tokenStore.readCachedProfileJson(), isNull);
    });

    test(
      'preserves local session when 200 response omits deleted=true',
      () async {
        final repo = buildRepo(
          MockClient(
            (_) async => http.Response(
              '{"deleted":false}',
              200,
              headers: {'content-type': 'application/json'},
            ),
          ),
        );

        await expectLater(
          repo.deleteAccount(),
          throwsA(
            isA<AuthFailure>().having(
              (f) => f.code,
              'code',
              AuthFailureCode.serverError,
            ),
          ),
        );

        expect(await tokenStore.readAccessToken(), 'access-1');
        expect(await tokenStore.readRefreshToken(), 'refresh-1');
        expect(await tokenStore.readCachedProfileJson(), isNotNull);
      },
    );

    test('preserves local session on 403 admin forbidden', () async {
      final repo = buildRepo(
        MockClient((_) async => http.Response('"Forbidden"', 403)),
      );

      await expectLater(
        repo.deleteAccount(),
        throwsA(
          isA<AuthFailure>().having(
            (f) => f.code,
            'code',
            AuthFailureCode.unknown,
          ),
        ),
      );

      expect(await tokenStore.readAccessToken(), 'access-1');
      expect(await tokenStore.readRefreshToken(), 'refresh-1');
      expect(await tokenStore.readCachedProfileJson(), isNotNull);
    });

    test('preserves local session on 429 rate limited', () async {
      final repo = buildRepo(
        MockClient((_) async => http.Response('"Too many requests"', 429)),
      );

      await expectLater(
        repo.deleteAccount(),
        throwsA(
          isA<AuthFailure>().having(
            (f) => f.code,
            'code',
            AuthFailureCode.rateLimited,
          ),
        ),
      );

      expect(await tokenStore.readAccessToken(), 'access-1');
      expect(await tokenStore.readRefreshToken(), 'refresh-1');
    });

    test('preserves local session on 500 server error', () async {
      final repo = buildRepo(
        MockClient((_) async => http.Response('boom', 500)),
      );

      await expectLater(
        repo.deleteAccount(),
        throwsA(
          isA<AuthFailure>().having(
            (f) => f.code,
            'code',
            AuthFailureCode.serverError,
          ),
        ),
      );

      expect(await tokenStore.readAccessToken(), 'access-1');
      expect(await tokenStore.readRefreshToken(), 'refresh-1');
    });

    test('preserves local session on network error', () async {
      final repo = buildRepo(
        MockClient((_) async => throw const SocketException('offline')),
      );

      await expectLater(repo.deleteAccount(), throwsA(isA<SocketException>()));

      expect(await tokenStore.readAccessToken(), 'access-1');
      expect(await tokenStore.readRefreshToken(), 'refresh-1');
    });

    test('clears local session on 401 session revoked', () async {
      final repo = buildRepo(
        MockClient((_) async => http.Response('"Unauthorized"', 401)),
      );

      await expectLater(
        repo.deleteAccount(),
        throwsA(
          isA<AuthFailure>().having(
            (f) => f.code,
            'code',
            AuthFailureCode.sessionRevoked,
          ),
        ),
      );

      expect(await tokenStore.readAccessToken(), isNull);
      expect(await tokenStore.readRefreshToken(), isNull);
    });
  });

  group('deleteUserSessionDatabase', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('delete_user_db_test_');
    });

    tearDown(() {
      deleteTempDir(tempDir);
    });

    test(
      'deletes sanitized user sqlite files and keeps unrelated databases',
      () async {
        const targetBase = 'enjoy_player_user_123_abc';
        final targetFiles = [
          File(p.join(tempDir.path, '$targetBase.sqlite')),
          File(p.join(tempDir.path, '$targetBase.sqlite-wal')),
          File(p.join(tempDir.path, '$targetBase.sqlite-shm')),
        ];
        final deviceDb = File(p.join(tempDir.path, 'enjoy_player.sqlite'));
        final otherDb = File(
          p.join(tempDir.path, 'enjoy_player_other_user.sqlite'),
        );
        for (final file in [...targetFiles, deviceDb, otherDb]) {
          await file.writeAsString('data');
        }

        await deleteUserSessionDatabase(
          'user:123/abc',
          databaseDirectory: () async => tempDir,
        );

        for (final file in targetFiles) {
          expect(await file.exists(), isFalse);
        }
        expect(await deviceDb.exists(), isTrue);
        expect(await otherDb.exists(), isTrue);
      },
    );
  });

  group('AuthCtrl.deleteAccount', () {
    test('throws AuthFailure when signed out', () async {
      final repo = _FakeAuthRepository();
      final container = ProviderContainer(
        overrides: [authRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      container.read(authCtrlProvider.notifier).state = const AsyncData(
        AuthSignedOut(),
      );

      await expectLater(
        container.read(authCtrlProvider.notifier).deleteAccount(),
        throwsA(
          isA<AuthFailure>().having(
            (f) => f.code,
            'code',
            AuthFailureCode.sessionRevoked,
          ),
        ),
      );
      expect(repo.deleteCalls, 0);
    });

    test(
      'transitions to AuthSignedOut and signs out Google on success',
      () async {
        final repo = _FakeAuthRepository();
        final google = _RecordingGoogleSignInService();
        final container = ProviderContainer(
          overrides: [
            authRepositoryProvider.overrideWithValue(repo),
            googleSignInServiceProvider.overrideWithValue(google),
          ],
        );
        addTearDown(container.dispose);

        await container.read(authCtrlProvider.future);
        await container.read(authCtrlProvider.notifier).deleteAccount();

        expect(repo.deleteCalls, 1);
        expect(google.signOutCalls, 1);
        expect(container.read(authCtrlProvider).value, isA<AuthSignedOut>());
      },
    );

    test('stays signed out when Google sign-out throws after delete', () async {
      final repo = _FakeAuthRepository();
      final google = _RecordingGoogleSignInService(shouldThrow: true);
      final container = ProviderContainer(
        overrides: [
          authRepositoryProvider.overrideWithValue(repo),
          googleSignInServiceProvider.overrideWithValue(google),
        ],
      );
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      await container.read(authCtrlProvider.notifier).deleteAccount();

      expect(google.signOutCalls, 1);
      expect(container.read(authCtrlProvider).value, isA<AuthSignedOut>());
    });

    test('keeps user signed in when backend deletion fails', () async {
      final repo = _FakeAuthRepository(
        deleteError: const AuthFailure(
          'Too many requests',
          code: AuthFailureCode.rateLimited,
        ),
      );
      final google = _RecordingGoogleSignInService();
      final container = ProviderContainer(
        overrides: [
          authRepositoryProvider.overrideWithValue(repo),
          googleSignInServiceProvider.overrideWithValue(google),
        ],
      );
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);

      await expectLater(
        container.read(authCtrlProvider.notifier).deleteAccount(),
        throwsA(
          isA<AuthFailure>().having(
            (f) => f.code,
            'code',
            AuthFailureCode.rateLimited,
          ),
        ),
      );

      expect(repo.deleteCalls, 1);
      expect(google.signOutCalls, 0);
      expect(container.read(authCtrlProvider).value, isA<AuthSignedIn>());
    });

    test(
      'transitions to AuthSignedOut and rethrows on 401 sessionRevoked',
      () async {
        final repo = _FakeAuthRepository(
          deleteError: const AuthFailure(
            'Unauthorized',
            code: AuthFailureCode.sessionRevoked,
          ),
        );
        final google = _RecordingGoogleSignInService();
        final container = ProviderContainer(
          overrides: [
            authRepositoryProvider.overrideWithValue(repo),
            googleSignInServiceProvider.overrideWithValue(google),
          ],
        );
        addTearDown(container.dispose);

        await container.read(authCtrlProvider.future);

        await expectLater(
          container.read(authCtrlProvider.notifier).deleteAccount(),
          throwsA(
            isA<AuthFailure>().having(
              (f) => f.code,
              'code',
              AuthFailureCode.sessionRevoked,
            ),
          ),
        );

        expect(repo.deleteCalls, 1);
        expect(google.signOutCalls, 0);
        expect(container.read(authCtrlProvider).value, isA<AuthSignedOut>());
      },
    );

    test(
      'slow deleteAccount success does not overwrite a newer session',
      () async {
        final completer = Completer<void>();
        final repo = _FakeAuthRepository(deleteCompleter: completer);
        final google = _RecordingGoogleSignInService();
        final container = ProviderContainer(
          overrides: [
            authRepositoryProvider.overrideWithValue(repo),
            googleSignInServiceProvider.overrideWithValue(google),
          ],
        );
        addTearDown(container.dispose);

        await container.read(authCtrlProvider.future);
        final pending = container
            .read(authCtrlProvider.notifier)
            .deleteAccount();
        container.read(authCtrlProvider.notifier).cancelSignIn();
        const newerProfile = UserProfile(
          id: 'user-99',
          email: 'new@example.com',
          name: 'New User',
        );
        container.read(authCtrlProvider.notifier).state = const AsyncData(
          AuthSignedIn(profile: newerProfile),
        );

        completer.complete();
        await pending;

        expect(google.signOutCalls, 0);
        expect(
          container.read(authCtrlProvider).value,
          const AuthSignedIn(profile: newerProfile),
        );
      },
    );

    test('slow deleteAccount 401 does not overwrite a newer session', () async {
      final completer = Completer<void>();
      final repo = _FakeAuthRepository(
        deleteCompleter: completer,
        deleteError: const AuthFailure(
          'Unauthorized',
          code: AuthFailureCode.sessionRevoked,
        ),
      );
      final container = ProviderContainer(
        overrides: [authRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      final pending = container.read(authCtrlProvider.notifier).deleteAccount();
      container.read(authCtrlProvider.notifier).cancelSignIn();
      const newerProfile = UserProfile(
        id: 'user-99',
        email: 'new@example.com',
        name: 'New User',
      );
      container.read(authCtrlProvider.notifier).state = const AsyncData(
        AuthSignedIn(profile: newerProfile),
      );

      completer.complete();
      await expectLater(
        pending,
        throwsA(
          isA<AuthFailure>().having(
            (f) => f.code,
            'code',
            AuthFailureCode.sessionRevoked,
          ),
        ),
      );

      expect(
        container.read(authCtrlProvider).value,
        const AuthSignedIn(profile: newerProfile),
      );
    });
  });
}
