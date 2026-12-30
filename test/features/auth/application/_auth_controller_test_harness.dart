import 'dart:async';

import 'package:enjoy_player/data/api/secure_token_store.dart';
import 'package:enjoy_player/data/api/services/auth_api.dart';
import 'package:enjoy_player/data/api/services/direct_uploads_api.dart';
import 'package:enjoy_player/features/auth/application/auth_repository_provider.dart';
import 'package:enjoy_player/features/auth/data/apple_sign_in_service.dart';
import 'package:enjoy_player/features/auth/data/auth_repository.dart';
import 'package:enjoy_player/features/auth/data/google_sign_in_service.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/auth_token_response.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

import '../../../fakes/fake_auth_repository.dart';
import '../../../fixtures/test_api_client.dart';
import '../../../helpers/fake_url_launcher_platform.dart';

class FakeGoogleSignInService extends GoogleSignInService {
  FakeGoogleSignInService({this.idToken});

  final String? idToken;
  bool signOutCalled = false;
  Object? signOutError;

  @override
  Future<String?> signInForIdToken() async => idToken;

  @override
  Future<void> signOut() async {
    signOutCalled = true;
    if (signOutError != null) throw signOutError!;
  }
}

class FakeAppleSignInService extends AppleSignInService {
  FakeAppleSignInService({this.credentials, this.signInError});

  final AppleSignInCredentials? credentials;
  final Object? signInError;

  @override
  Future<AppleSignInCredentials?> signIn() async {
    if (signInError != null) throw signInError!;
    return credentials;
  }
}

class SignOutTrackingAuthRepository extends AuthRepository {
  SignOutTrackingAuthRepository()
    : super(
        authApi: () {
          final sharedClient = createTestApiClient(
            baseUrl: 'https://enjoy.bot',
          );
          return AuthApi(authClient: sharedClient, userClient: sharedClient);
        }(),
        directUploadsApi: DirectUploadsApi(
          createTestApiClient(baseUrl: 'https://enjoy.bot'),
        ),
        tokenStore: SecureTokenStore(const FlutterSecureStorage()),
        getBaseUrl: () async => 'https://enjoy.bot',
      );

  @override
  Future<OtpSendResponse> sendOtp({required String email}) async =>
      const OtpSendResponse(requestId: 'r1', expiresIn: 600, resendAfter: 30);

  @override
  Future<AuthState> loadInitialAuthState() async => const AuthSignedOut();

  final List<String> signOutCalls = <String>[];
  final List<String?> revokedTokens = <String?>[];
  String? storedRefreshToken = 'refresh-token-1';
  Completer<void>? revokeGate;

  @override
  Future<String?> readRefreshToken() async {
    signOutCalls.add('read');
    return storedRefreshToken;
  }

  @override
  Future<void> revokeRefreshTokenBestEffort(String? refreshToken) async {
    signOutCalls.add('revoke');
    revokedTokens.add(refreshToken);
    if (revokeGate != null) {
      await revokeGate!.future;
    }
  }

  @override
  Future<void> clearSession() async {
    signOutCalls.add('clear');
    await super.clearSession();
  }
}

class ThrowingGoogleSignInService extends GoogleSignInService {
  @override
  Future<void> signOut() => throw StateError('google sign-out unavailable');
}

/// Reproduces a server-side PKCE exchange that succeeds before token
/// persistence throws a non-[AuthFailure] exception (e.g. a keychain
/// `PlatformException`).
class PersistFailsAuthRepository extends SignOutTrackingAuthRepository {
  @override
  Future<UserProfile> exchangePkceCode({
    required String code,
    required String codeVerifier,
    required String redirectUri,
  }) => Future.error(
    PlatformException(
      code: 'Unexpected security result code',
      message: 'Code: -25299, Message: item already exists',
      details: -25299,
    ),
  );
}

FakeUrlLauncherPlatform setupAuthControllerTestEnv() {
  FlutterSecureStorage.setMockInitialValues({});
  final fakeUrlLauncher = FakeUrlLauncherPlatform();
  UrlLauncherPlatform.instance = fakeUrlLauncher;
  return fakeUrlLauncher;
}

ProviderContainer authTestContainer({
  required FakeAuthRepository repo,
  GoogleSignInService? google,
  AppleSignInService? apple,
}) => ProviderContainer(
  overrides: [
    authRepositoryProvider.overrideWithValue(repo),
    if (google != null) googleSignInServiceProvider.overrideWithValue(google),
    if (apple != null) appleSignInServiceProvider.overrideWithValue(apple),
  ],
);
