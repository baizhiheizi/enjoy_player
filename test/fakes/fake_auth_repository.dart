import 'dart:async';

import 'package:enjoy_player/data/api/secure_token_store.dart';
import 'package:enjoy_player/data/api/services/auth_api.dart';
import 'package:enjoy_player/data/api/services/direct_uploads_api.dart';
import 'package:enjoy_player/features/auth/data/auth_repository.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/auth_token_response.dart';
import 'package:enjoy_player/features/auth/domain/update_profile_request.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../fixtures/test_api_client.dart';

/// Controllable [AuthRepository] double for auth controller and flow tests.
class FakeAuthRepository extends AuthRepository {
  FakeAuthRepository({
    this.initialState = const AuthSignedOut(),
    this.initialStateError,
    this.signInGoogleError,
    this.signInAppleError,
    this.signInAppleGate,
    this.verifyOtpError,
    this.exchangePkceError,
    this.fetchProfileResult,
    this.fetchGate,
    this.updateProfileResult,
    this.updateAvatarResult,
    this.sendOtpDelay,
    this.profile = kTestUserProfile,
    this.secondaryProfile = kTestSecondaryUserProfile,
    this.baseUrl = 'https://enjoy.bot',
    this.deleteAccountError,
    this.deleteCompleter,
  }) : super(
         authApi: () {
           final client = createTestApiClient(baseUrl: baseUrl);
           return AuthApi(authClient: client, userClient: client);
         }(),
         directUploadsApi: DirectUploadsApi(
           createTestApiClient(baseUrl: baseUrl),
         ),
         tokenStore: SecureTokenStore(const FlutterSecureStorage()),
         getBaseUrl: () async => baseUrl,
       );

  final AuthState initialState;
  final Object? initialStateError;
  final Object? signInGoogleError;
  final Object? signInAppleError;
  final Completer<void>? signInAppleGate;
  final Object? verifyOtpError;
  final Object? exchangePkceError;
  final UserProfile? fetchProfileResult;
  final Completer<void>? fetchGate;
  final UserProfile? updateProfileResult;
  final UserProfile? updateAvatarResult;
  final Duration? sendOtpDelay;
  final UserProfile profile;
  final UserProfile secondaryProfile;
  final String baseUrl;
  final Object? deleteAccountError;
  final Completer<void>? deleteCompleter;

  String? lastOtpEmail;
  String? lastVerifyCode;
  String? lastExchangeCode;
  UpdateProfileRequest? lastUpdateRequest;
  List<int>? lastAvatarBytes;
  String? lastAvatarFilename;
  String? lastAvatarContentType;
  bool clearSessionCalled = false;
  bool deleteAccountCalled = false;
  int deleteCalls = 0;

  @override
  Future<AuthState> loadInitialAuthState() async {
    if (initialStateError != null) throw initialStateError!;
    return initialState;
  }

  @override
  Future<UserProfile> signInGoogle({required String idToken}) async {
    if (signInGoogleError != null) throw signInGoogleError!;
    return profile;
  }

  @override
  Future<UserProfile> signInApple({
    required String identityToken,
    required String authorizationCode,
    Map<String, String>? fullName,
  }) async {
    await signInAppleGate?.future;
    if (signInAppleError != null) throw signInAppleError!;
    return profile;
  }

  @override
  Future<OtpSendResponse> sendOtp({required String email}) async {
    lastOtpEmail = email;
    if (sendOtpDelay != null) {
      await Future<void>.delayed(sendOtpDelay!);
    }
    return const OtpSendResponse(
      requestId: 'req-1',
      expiresIn: 600,
      resendAfter: 30,
    );
  }

  @override
  Future<UserProfile> verifyOtp({
    required String requestId,
    required String email,
    required String code,
  }) async {
    lastVerifyCode = code;
    if (verifyOtpError != null) throw verifyOtpError!;
    return profile;
  }

  @override
  Future<UserProfile> exchangePkceCode({
    required String code,
    required String codeVerifier,
    required String redirectUri,
  }) async {
    lastExchangeCode = code;
    if (exchangePkceError != null) throw exchangePkceError!;
    return profile;
  }

  @override
  Future<Uri> buildPkceAuthorizeUri({
    required String redirectUri,
    required String codeChallenge,
    required String state,
  }) async => Uri.parse(
    '$baseUrl/api/v1/auth/authorize'
    '?client_id=enjoy_player&redirect_uri=$redirectUri'
    '&code_challenge=$codeChallenge&code_challenge_method=S256'
    '&state=$state',
  );

  @override
  Future<UserProfile> fetchProfile() async {
    await fetchGate?.future;
    return fetchProfileResult ?? secondaryProfile;
  }

  @override
  Future<UserProfile> updateProfile(UpdateProfileRequest request) async {
    lastUpdateRequest = request;
    return updateProfileResult ?? secondaryProfile;
  }

  @override
  Future<UserProfile> updateAvatar({
    required List<int> bytes,
    required String filename,
    String? contentType,
  }) async {
    lastAvatarBytes = bytes;
    lastAvatarFilename = filename;
    lastAvatarContentType = contentType;
    return updateAvatarResult ?? secondaryProfile;
  }

  @override
  Future<void> clearSession() async {
    clearSessionCalled = true;
  }

  @override
  Future<void> deleteAccount() async {
    deleteAccountCalled = true;
    deleteCalls++;
    await deleteCompleter?.future;
    if (deleteAccountError != null) throw deleteAccountError!;
  }
}
