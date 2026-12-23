/// Persists session tokens + profile cache; calls [AuthApi].
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart' show PlatformException;
import 'package:logging/logging.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:enjoy_player/core/application/in_flight_op.dart';
import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/validation/trim_trailing_slashes.dart';
import 'package:enjoy_player/data/api/api_client_provider.dart';
import 'package:enjoy_player/data/api/api_exception.dart';
import 'package:enjoy_player/data/api/secure_token_store.dart';
import 'package:enjoy_player/data/api/services/auth_api.dart';
import 'package:enjoy_player/data/api/services/direct_uploads_api.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/data/auth_failure_mapper.dart';
import 'package:enjoy_player/features/auth/data/auth_session_revalidator.dart';
import 'package:enjoy_player/features/auth/domain/auth_platform_support.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/auth_token_response.dart';
import 'package:enjoy_player/features/auth/domain/avatar_pick_constraints.dart';
import 'package:enjoy_player/features/auth/domain/update_profile_request.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';

export 'package:enjoy_player/features/auth/data/auth_failure_mapper.dart'
    show authFailureCodeForApiException;

part 'auth_repository.g.dart';

final Logger _log = logNamed('auth');

@Riverpod(keepAlive: true)
AuthRepository authRepository(Ref ref) {
  final userClient = ref.watch(apiClientProvider);
  final repo = AuthRepository(
    authApi: AuthApi(
      authClient: ref.watch(authApiClientProvider),
      userClient: userClient,
    ),
    directUploadsApi: DirectUploadsApi(userClient),
    tokenStore: ref.watch(secureTokenStoreProvider),
    getBaseUrl: () => ref.read(apiBaseUrlProvider.future),
    onSessionLost: () => ref.invalidate(authCtrlProvider),
  );

  registerOn401RefreshCallback(() async {
    final ok = await repo.refreshSession();
    if (!ok) {
      final hasToken = await repo.hasAccessToken();
      if (!hasToken) {
        ref.invalidate(authCtrlProvider);
      }
    }
    return ok;
  });
  ref.onDispose(clearOn401RefreshCallback);

  return repo;
}

class AuthRepository {
  AuthRepository({
    required this._authApi,
    required this._directUploadsApi,
    required this._tokenStore,
    required this._getBaseUrl,
    this.onSessionLost,
  });

  final AuthApi _authApi;
  final DirectUploadsApi _directUploadsApi;
  final SecureTokenStore _tokenStore;
  int _sessionGeneration = 0;
  final Future<String> Function() _getBaseUrl;

  /// Invoked when a background session revalidation started by
  /// [loadInitialAuthState] finds the session revoked and no usable token
  /// left — wired by `authRepositoryProvider` to invalidate
  /// `authCtrlProvider` so the UI transitions to signed-out.
  final void Function()? onSessionLost;

  late final AuthSessionRevalidator _revalidator = AuthSessionRevalidator(
    refreshSession: refreshSession,
    hasAccessToken: hasAccessToken,
    readOnSessionLost: () => onSessionLost,
    log: _log,
  );

  /// In-flight session revalidation kicked by the most recent
  /// [loadInitialAuthState] that found an expired token plus a cached
  /// profile, or `null` when no revalidation is running. Tests use it to
  /// await the background refresh; production code treats revalidation as
  /// fire-and-forget.
  @visibleForTesting
  Future<void>? get sessionRevalidation => _revalidator.inFlight;

  /// Single-flight guard for [refreshSession].
  ///
  /// When multiple concurrent API calls hit a 401 from an expired access
  /// token, they all enter the 401-retry path at once and would each call
  /// `POST /api/v1/auth/refresh`. The backend
  /// ([`RefreshTokenRotator`](https://github.com/baizhiheizi/enjoy_web/blob/main/app/services/native_auth/refresh_token_rotator.rb))
  /// rotates the refresh token eagerly on first receipt, so the second /
  /// third / … concurrent calls would see HTTP 401 `Invalid refresh token`
  /// and [clearSession] would fire — signing the user out. Sharing a single
  /// in-flight `Future` keeps a burst of parallel 401s down to one refresh
  /// round-trip.
  final InFlightOp<bool> _refreshFlight = InFlightOp<bool>();

  Future<UserProfile> signInGoogle({required String idToken}) =>
      _completeSignIn(
        _authApi.signInGoogle(
          idToken: idToken,
          platform: authGooglePlatformParam(),
        ),
      );

  Future<UserProfile> signInApple({
    required String identityToken,
    required String authorizationCode,
    Map<String, String>? fullName,
  }) => _completeSignIn(
    _authApi.signInApple(
      identityToken: identityToken,
      authorizationCode: authorizationCode,
      fullName: fullName,
    ),
  );

  Future<OtpSendResponse> sendOtp({required String email}) =>
      _guardApi(() async {
        final m = await _authApi.sendOtp(email: email.trim());
        return OtpSendResponse.fromJson(m);
      }, revokeSession: false);

  Future<UserProfile> verifyOtp({
    required String requestId,
    required String email,
    required String code,
  }) => _completeSignIn(
    _authApi.verifyOtp(
      requestId: requestId,
      email: email.trim(),
      code: code.trim(),
    ),
  );

  Future<UserProfile> exchangePkceCode({
    required String code,
    required String codeVerifier,
    required String redirectUri,
  }) => _completeSignIn(
    _authApi.exchangeAuthorizationCode(
      code: code,
      codeVerifier: codeVerifier,
      redirectUri: redirectUri,
    ),
  );

  Future<Uri> buildPkceAuthorizeUri({
    required String redirectUri,
    required String codeChallenge,
    required String state,
  }) async {
    final base = trimTrailingSlashes(await _getBaseUrl());
    return Uri.parse('$base/api/v1/auth/authorize').replace(
      queryParameters: {
        'client_id': 'enjoy_player',
        'redirect_uri': redirectUri,
        'code_challenge': codeChallenge,
        'code_challenge_method': 'S256',
        'prompt': 'select_account',
        'state': state,
      },
    );
  }

  Future<bool> refreshSession() => _refreshFlight.run((_) => _refreshSession());

  Future<bool> _refreshSession() async {
    final generation = _sessionGeneration;
    try {
      final refresh = await _tokenStore.readRefreshToken();
      if (generation != _sessionGeneration ||
          refresh == null ||
          refresh.isEmpty) {
        return false;
      }
      final m = await _authApi.refresh(refreshToken: refresh);
      if (generation != _sessionGeneration) return false;
      final tokens = AuthTokenResponse.fromJson(m);
      await _persistTokens(tokens);
      return true;
    } on ApiException catch (e) {
      _log.warning('refresh session failed', e);
      if (generation == _sessionGeneration &&
          shouldRevokeAuthSessionOnApiException(e)) {
        try {
          await clearSession();
        } catch (e2, st2) {
          _log.warning('clearSession failed during refresh', e2, st2);
        }
      }
      return false;
    } catch (e, st) {
      _log.warning('refresh session failed', e, st);
      return false;
    }
  }

  /// Single mapping point for transport failures raised by the auth API.
  ///
  /// A rejected session (HTTP 401 or 403) clears the local tokens before the
  /// [AuthFailure] surfaces — see [AuthFailureCode.sessionRevoked]. Pass
  /// `revokeSession: false` for calls that run without an established session
  /// (sign-in, OTP request, and the profile fetch that follows a sign-in).
  Future<T> _guardApi<T>(
    Future<T> Function() call, {
    bool revokeSession = true,
  }) async {
    final generation = _sessionGeneration;
    try {
      return await call();
    } on ApiException catch (e) {
      if (revokeSession &&
          generation == _sessionGeneration &&
          shouldRevokeAuthSessionOnApiException(e)) {
        try {
          await clearSession();
        } catch (e2, st2) {
          _log.warning('clearSession failed', e2, st2);
        }
      }
      throw AuthFailure(e.message, code: authFailureCodeForApiException(e));
    }
  }

  Future<UserProfile> fetchProfile() => _fetchProfile(revokeSession: true);

  Future<UserProfile> _fetchProfile({required bool revokeSession}) =>
      _guardApi(() async {
        final generation = _sessionGeneration;
        final m = await _authApi.profile();
        final profile = UserProfile.fromJson(m);
        if (generation == _sessionGeneration) await _cacheProfile(profile);
        return profile;
      }, revokeSession: revokeSession);

  Future<UserProfile> updateProfile(UpdateProfileRequest request) =>
      _guardApi(() async {
        final body = request.toUserJson();
        if (body.isEmpty) {
          return await fetchProfile();
        }
        final generation = _sessionGeneration;
        final m = await _authApi.updateProfile(body);
        final profile = UserProfile.fromJson(m);
        if (generation == _sessionGeneration) await _cacheProfile(profile);
        return profile;
      });

  /// Direct-uploads [bytes] then attaches via `user.avatar` signed_id.
  Future<UserProfile> updateAvatar({
    required List<int> bytes,
    required String filename,
    String? contentType,
  }) async {
    final mime = contentType?.trim().isNotEmpty == true
        ? contentType!.trim().toLowerCase()
        : avatarContentTypeForFilename(filename);
    final failure = validateAvatarPick(
      byteLength: bytes.length,
      filename: filename,
      contentType: mime,
    );
    if (failure != null) {
      throw AuthFailure(switch (failure) {
        AvatarPickFailure.empty => 'Avatar file is empty',
        AvatarPickFailure.tooLarge => 'Avatar must be 2 MB or smaller',
        AvatarPickFailure.unsupportedType =>
          'Avatar must be JPEG, PNG, or WebP',
      }, code: AuthFailureCode.unknown);
    }
    if (mime == null) {
      throw const AuthFailure(
        'Avatar must be JPEG, PNG, or WebP',
        code: AuthFailureCode.unknown,
      );
    }

    return _guardApi(() async {
      final generation = _sessionGeneration;
      final signedId = await _directUploadsApi.uploadBlob(
        bytes: bytes,
        filename: filename,
        contentType: mime,
      );
      _requireCurrentSession(generation);
      return await updateProfile(
        UpdateProfileRequest(avatarSignedId: signedId),
      );
    });
  }

  Future<UserProfile?> readCachedProfile() => _readOrNull(
    _tokenStore.readCachedProfileJson,
  ).then(_decodeCachedProfileJson);

  static UserProfile? _decodeCachedProfileJson(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      return UserProfile.fromJson(decoded);
    } catch (_) {
      return null;
    }
  }

  Future<bool> hasAccessToken() async {
    final t = await _tokenStore.readAccessToken();
    return t != null && t.isNotEmpty;
  }

  Future<AuthState> loadInitialAuthState() async {
    final reads = await Future.wait(
      _secureStorageReads().map((read) => _readOrNull(read)),
    );
    final accessToken = reads[0];
    final expiresAtRaw = reads[1];
    final cachedProfileJson = reads[2];

    if (accessToken == null || accessToken.isEmpty) {
      await _tokenStore.clearCachedProfile();
      return const AuthSignedOut();
    }

    final cached = _decodeCachedProfileJson(cachedProfileJson);
    final tokenExpired = _isExpiredToken(expiresAtRaw);

    if (cached != null) {
      if (tokenExpired) {
        _revalidator.start();
      }
      return AuthSignedIn(profile: cached);
    }

    if (tokenExpired) {
      final refreshed = await refreshSession();
      if (!refreshed) {
        return const AuthSignedOut();
      }
    }

    try {
      final profile = await fetchProfile();
      return AuthSignedIn(profile: profile);
    } on AuthFailure {
      await clearSession();
      return const AuthSignedOut();
    } catch (e, st) {
      _log.warning('loadInitialAuthState: profile fetch failed', e, st);
      return const AuthSignedOut();
    }
  }

  List<Future<String?> Function()> _secureStorageReads() => [
    _tokenStore.readAccessToken,
    _tokenStore.readTokenExpiresAt,
    _tokenStore.readCachedProfileJson,
  ];

  Future<String?> _readOrNull(Future<String?> Function() read) async {
    try {
      return await read();
    } on PlatformException catch (e, st) {
      _log.warning('loadInitialAuthState: secure storage read failed', e, st);
      return null;
    }
  }

  static bool _isExpiredToken(String? expiresAtRaw) {
    if (expiresAtRaw == null || expiresAtRaw.isEmpty) return false;
    final expiresAt = DateTime.tryParse(expiresAtRaw);
    if (expiresAt == null) return false;
    return DateTime.now().toUtc().isAfter(expiresAt);
  }

  Future<String?> readRefreshToken() => _tokenStore.readRefreshToken();

  /// Revokes [refreshToken] on the server, swallowing every failure.
  ///
  /// Never throws: an absent or empty token is skipped, and a failed or
  /// timed-out request is logged. Callers can fire this without a guard.
  Future<void> revokeRefreshTokenBestEffort(String? refreshToken) async {
    if (refreshToken == null || refreshToken.isEmpty) return;
    try {
      await _authApi
          .logout(refreshToken: refreshToken)
          .timeout(const Duration(seconds: 3));
    } catch (e, st) {
      _log.warning('server logout revoke failed', e, st);
    }
  }

  Future<void> clearSession() async {
    _sessionGeneration++;
    await _tokenStore.clearAllAuthSecrets();
  }

  /// Permanently deletes the signed-in account and clears local session
  /// secrets only after the server confirms deletion.
  ///
  /// HTTP `401` clears local session tokens before rethrowing
  /// [AuthFailureCode.sessionRevoked]. HTTP `403`, `429`, `5xx`, and network
  /// errors leave the local session intact.
  Future<void> deleteAccount() async {
    final generation = _sessionGeneration;
    Map<String, dynamic> response;
    try {
      response = await _authApi.deleteProfile();
    } on ApiException catch (e) {
      if (generation == _sessionGeneration && e.statusCode == 401) {
        try {
          await clearSession();
        } catch (e2, st2) {
          _log.warning('clearSession failed', e2, st2);
        }
      }
      throw AuthFailure(
        e.message,
        code: e.statusCode == 403
            ? AuthFailureCode.unknown
            : authFailureCodeForApiException(e),
      );
    }
    if (response['deleted'] != true) {
      throw const AuthFailure(
        'Account deletion was not confirmed',
        code: AuthFailureCode.serverError,
      );
    }
    if (generation == _sessionGeneration) {
      await clearSession();
    }
  }

  Future<UserProfile> _completeSignIn(
    Future<Map<String, dynamic>> request,
  ) async {
    final original = _sessionGeneration;
    try {
      return await _guardApi(() async {
        final m = await request;
        _requireCurrentSession(original);
        final tokens = AuthTokenResponse.fromJson(m);
        final generation = ++_sessionGeneration;
        await _tokenStore.clearCachedProfile();
        _requireCurrentSession(generation);
        await _persistTokens(tokens);
        _requireCurrentSession(generation);
        if (tokens.user != null) {
          await _cacheProfile(tokens.user!);
          return tokens.user!;
        }
        return await _fetchProfile(revokeSession: false);
      }, revokeSession: false);
    } on FormatException catch (e) {
      throw AuthFailure(e.message, code: AuthFailureCode.invalidCredentials);
    }
  }

  void _requireCurrentSession(int generation) {
    if (generation != _sessionGeneration) {
      throw const AuthFailure('Account session ended');
    }
  }

  Future<void> _persistTokens(AuthTokenResponse tokens) async {
    final expiresAt = DateTime.now()
        .add(Duration(seconds: tokens.expiresIn))
        .toUtc();
    await Future.wait([
      _tokenStore.writeAccessToken(tokens.accessToken),
      _tokenStore.writeRefreshToken(tokens.refreshToken),
      _tokenStore.writeTokenExpiresAt(expiresAt.toIso8601String()),
    ]);
  }

  Future<void> _cacheProfile(UserProfile profile) async {
    await _tokenStore.writeCachedProfileJson(jsonEncode(profile.toJson()));
  }
}
