/// Sign-in, profile fetch, and session lifecycle.
library;

import 'dart:async';
import 'dart:ui' show Locale;

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:logging/logging.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:enjoy_player/core/application/single_flight_gate.dart';
import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/platform/linux_url_scheme_handler.dart';
import 'package:enjoy_player/data/db/device_global_database_provider.dart';
import 'package:enjoy_player/data/files/bounded_disk_cache.dart';
import 'package:enjoy_player/features/auth/application/auth_repository_provider.dart';
import 'package:enjoy_player/features/auth/application/auth_session_lost_hook.dart';
import 'package:enjoy_player/features/auth/data/apple_sign_in_service.dart';
import 'package:enjoy_player/features/auth/data/google_sign_in_service.dart';
import 'package:enjoy_player/features/auth/domain/auth_callback.dart';
import 'package:enjoy_player/features/auth/domain/auth_platform_support.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/pkce.dart';
import 'package:enjoy_player/features/auth/domain/update_profile_request.dart';

part 'auth_controller.g.dart';

final Logger _log = logNamed('auth');

const _pkceFlowTimeout = Duration(minutes: 5);

@Riverpod(keepAlive: true)
class AuthCtrl extends _$AuthCtrl {
  Timer? _pkceTimeoutTimer;
  final SingleFlightGate _flowGate = SingleFlightGate();

  @override
  Future<AuthState> build() async {
    final sessionLostHook = ref.read(authSessionLostHookProvider);
    void onSessionLost() {
      if (ref.mounted) {
        ref.invalidateSelf();
      }
    }

    sessionLostHook.register(onSessionLost);
    ref.onDispose(() {
      sessionLostHook.clear(onSessionLost);
      _cancelPkceTimeout();
    });
    final sw = Stopwatch()..start();
    _log.info('auth: loadInitialAuthState start');
    try {
      final state = await ref
          .read(authRepositoryProvider)
          .loadInitialAuthState();
      _log.info(
        'auth: loadInitialAuthState done in ${sw.elapsedMilliseconds}ms '
        '(${state.runtimeType})',
      );
      return state;
    } catch (e, st) {
      _log.warning(
        'auth: loadInitialAuthState failed after ${sw.elapsedMilliseconds}ms',
        e,
        st,
      );
      rethrow;
    }
  }

  void cancelSignIn() {
    _flowGate.bump();
    _cancelPkceTimeout();
    final current = state.value;
    if (authFlowInProgress(current ?? const AuthSignedOut())) {
      state = const AsyncData(AuthSignedOut());
    }
  }

  Future<void> signInWithGoogle() async {
    final google = ref.read(googleSignInServiceProvider);
    final repo = ref.read(authRepositoryProvider);
    final gen = _flowGate.bump();
    try {
      final idToken = await google.signInForIdToken();
      if (!ref.mounted || _flowGate.isStale(gen)) return;
      if (idToken == null) return;
      final profile = await repo.signInGoogle(idToken: idToken);
      if (!ref.mounted || _flowGate.isStale(gen)) return;
      state = AsyncData(AuthSignedIn(profile: profile));
    } on AuthFailure {
      if (!ref.mounted || _flowGate.isStale(gen)) return;
      rethrow;
    } catch (e, st) {
      if (!ref.mounted || _flowGate.isStale(gen)) return;
      _log.warning('google sign-in failed', e, st);
      Error.throwWithStackTrace(
        AuthFailure('$e', code: AuthFailureCode.unknown),
        st,
      );
    }
  }

  Future<void> signInWithApple() async {
    final apple = ref.read(appleSignInServiceProvider);
    final repo = ref.read(authRepositoryProvider);
    final gen = _flowGate.bump();
    try {
      final credentials = await apple.signIn();
      if (!ref.mounted || _flowGate.isStale(gen)) return;
      if (credentials == null) return;
      final profile = await repo.signInApple(
        identityToken: credentials.identityToken,
        authorizationCode: credentials.authorizationCode,
        fullName: credentials.fullName,
      );
      if (!ref.mounted || _flowGate.isStale(gen)) return;
      state = AsyncData(AuthSignedIn(profile: profile));
    } on SignInWithAppleAuthorizationException catch (e, st) {
      if (e.code == AuthorizationErrorCode.canceled) return;
      if (!ref.mounted || _flowGate.isStale(gen)) return;
      _log.warning(
        'apple sign-in authorization failed: ${e.code} ${e.message}',
      );
      Error.throwWithStackTrace(
        AuthFailure(e.message, code: AuthFailureCode.invalidCredentials),
        st,
      );
    } on AuthFailure {
      if (!ref.mounted || _flowGate.isStale(gen)) return;
      rethrow;
    } catch (e, st) {
      if (!ref.mounted || _flowGate.isStale(gen)) return;
      _log.warning('apple sign-in failed', e, st);
      Error.throwWithStackTrace(
        AuthFailure('$e', code: AuthFailureCode.unknown),
        st,
      );
    }
  }

  Future<void> sendOtp({required String email}) async {
    final repo = ref.read(authRepositoryProvider);
    final gen = _flowGate.bump();
    _cancelPkceTimeout();
    final response = await repo.sendOtp(email: email);
    if (!ref.mounted || _flowGate.isStale(gen)) return;
    state = AsyncData(
      AuthAwaitingOtp(
        requestId: response.requestId,
        email: email.trim(),
        resendAfterSeconds: response.resendAfter,
        startedAt: DateTime.now(),
      ),
    );
  }

  Future<void> verifyOtp({required String code}) async {
    final current = state.value;
    if (current is! AuthAwaitingOtp) {
      throw const AuthFailure('No OTP sign-in in progress');
    }
    final repo = ref.read(authRepositoryProvider);
    final gen = _flowGate.bump();
    final profile = await repo.verifyOtp(
      requestId: current.requestId,
      email: current.email,
      code: code,
    );
    if (!ref.mounted || _flowGate.isStale(gen)) return;
    state = AsyncData(AuthSignedIn(profile: profile));
  }

  Future<void> resendOtp() async {
    final current = state.value;
    if (current is! AuthAwaitingOtp) return;
    await sendOtp(email: current.email);
  }

  Future<void> startWebPkceSignIn() async {
    final repo = ref.read(authRepositoryProvider);
    final gen = _flowGate.bump();
    _cancelPkceTimeout();
    final pkce = generatePkcePair();
    final oauthState = generateOAuthState();
    final redirectUri = authPkceRedirectUri();
    final authorizeUri = await repo.buildPkceAuthorizeUri(
      redirectUri: redirectUri,
      codeChallenge: pkce.challenge,
      state: oauthState,
    );
    if (!ref.mounted || _flowGate.isStale(gen)) return;
    state = AsyncData(
      AuthSigningInWebPkce(
        oauthState: oauthState,
        codeVerifier: pkce.verifier,
        redirectUri: redirectUri,
        startedAt: DateTime.now(),
      ),
    );
    _pkceTimeoutTimer = Timer(_pkceFlowTimeout, () {
      if (!ref.mounted || _flowGate.isStale(gen)) return;
      final s = state.value;
      if (s is AuthSigningInWebPkce) {
        state = const AsyncData(AuthSignedOut());
      }
    });
    final bool launched;
    try {
      if (defaultTargetPlatform == TargetPlatform.linux) {
        await ensureEnjoyplayerSchemeHandler();
        if (!ref.mounted || _flowGate.isStale(gen)) return;
      }
      launched = await launchUrl(
        authorizeUri,
        mode: LaunchMode.externalApplication,
      );
    } catch (e, st) {
      if (ref.mounted && !_flowGate.isStale(gen)) {
        _cancelPkceTimeout();
        state = const AsyncData(AuthSignedOut());
      }
      Error.throwWithStackTrace(e, st);
    }
    if (!launched) {
      if (!ref.mounted || _flowGate.isStale(gen)) return;
      _cancelPkceTimeout();
      state = const AsyncData(AuthSignedOut());
      throw const AuthFailure('Could not open sign-in browser');
    }
  }

  Future<void> handleAuthCallbackUri(Uri uri) async {
    final current = state.value;
    if (current is! AuthSigningInWebPkce) {
      _log.info('auth callback ignored: no web PKCE flow in progress');
      return;
    }
    final parsed = parseAuthCallbackUri(uri);
    if (parsed == null) {
      _log.warning('auth callback ignored: invalid uri or missing params');
      return;
    }
    if (parsed.state != current.oauthState) {
      _log.warning('auth callback ignored: state mismatch');
      return;
    }
    final gen = _flowGate.generation;
    final repo = ref.read(authRepositoryProvider);
    try {
      final profile = await repo.exchangePkceCode(
        code: parsed.code,
        codeVerifier: current.codeVerifier,
        redirectUri: current.redirectUri,
      );
      if (!ref.mounted || _flowGate.isStale(gen)) return;
      _cancelPkceTimeout();
      state = AsyncData(AuthSignedIn(profile: profile));
    } on AuthFailure {
      if (!ref.mounted || _flowGate.isStale(gen)) return;
      _cancelPkceTimeout();
      state = const AsyncData(AuthSignedOut());
      rethrow;
    } catch (e, st) {
      if (!ref.mounted || _flowGate.isStale(gen)) return;
      _cancelPkceTimeout();
      state = const AsyncData(AuthSignedOut());
      _log.warning('web PKCE callback failed', e, st);
      Error.throwWithStackTrace(
        AuthFailure('$e', code: AuthFailureCode.unknown),
        st,
      );
    }
  }

  Future<void> signOut() async {
    _flowGate.bump();
    _cancelPkceTimeout();
    final repo = ref.read(authRepositoryProvider);
    String? refreshToken;
    try {
      refreshToken = await repo.readRefreshToken();
    } catch (e, st) {
      _log.warning('failed to read refresh token before sign-out', e, st);
    }
    await repo.clearSession();
    setActiveDefaultAudioCacheScope(null);
    if (ref.mounted) {
      state = const AsyncData(AuthSignedOut());
    }
    unawaited(clearDefaultAccountAudioCaches());
    unawaited(repo.revokeRefreshTokenBestEffort(refreshToken));
    if (!ref.mounted) return;
    try {
      await ref.read(googleSignInServiceProvider).signOut();
    } catch (e, st) {
      _log.warning('google sign-out failed after session cleared', e, st);
    }
  }

  /// Permanently deletes the signed-in account and wipes local session state
  /// only after the server confirms deletion.
  Future<void> deleteAccount() async {
    final current = state.value;
    if (current is! AuthSignedIn) {
      throw const AuthFailure(
        'Not signed in',
        code: AuthFailureCode.sessionRevoked,
      );
    }
    final userId = current.profile.id;
    final generation = _flowGate.generation;
    final repo = ref.read(authRepositoryProvider);
    try {
      await repo.deleteAccount();
    } on AuthFailure catch (e) {
      if (e.code == AuthFailureCode.sessionRevoked &&
          !_flowGate.isStale(generation) &&
          ref.mounted) {
        _flowGate.bump();
        _cancelPkceTimeout();
        state = const AsyncData(AuthSignedOut());
      }
      rethrow;
    }
    final isCurrentFlow = !_flowGate.isStale(generation) && ref.mounted;
    if (isCurrentFlow) {
      _flowGate.bump();
      _cancelPkceTimeout();
      state = const AsyncData(AuthSignedOut());
    }
    final activeUserId = ref.mounted ? accountId(state.value) : null;
    if (activeUserId != userId) {
      unawaited(clearDefaultAccountAudioCacheScope(userId));
      try {
        await deleteUserSessionDatabase(userId);
      } catch (e, st) {
        _log.warning(
          'user database deletion failed after account deletion',
          e,
          st,
        );
      }
    }
    if (isCurrentFlow) {
      try {
        await ref.read(googleSignInServiceProvider).signOut();
      } catch (e, st) {
        _log.warning('google sign-out failed after account deletion', e, st);
      }
    }
  }

  Future<void> refreshProfile() async {
    final cur = state.value;
    if (cur is! AuthSignedIn) return;
    final generation = _flowGate.generation;
    final profile = await ref.read(authRepositoryProvider).fetchProfile();
    if (!_flowGate.isStale(generation) && ref.mounted) {
      state = AsyncData(AuthSignedIn(profile: profile));
    }
  }

  Future<void> updateProfile(UpdateProfileRequest request) async {
    final cur = state.value;
    if (cur is! AuthSignedIn) {
      throw const AuthFailure(
        'Not signed in',
        code: AuthFailureCode.sessionRevoked,
      );
    }
    final generation = _flowGate.generation;
    final profile = await ref
        .read(authRepositoryProvider)
        .updateProfile(request);
    if (!_flowGate.isStale(generation) && ref.mounted) {
      state = AsyncData(AuthSignedIn(profile: profile));
    }
  }

  Future<void> updateAvatar({
    required List<int> bytes,
    required String filename,
    String? contentType,
  }) async {
    final cur = state.value;
    if (cur is! AuthSignedIn) {
      throw const AuthFailure(
        'Not signed in',
        code: AuthFailureCode.sessionRevoked,
      );
    }
    final generation = _flowGate.generation;
    final profile = await ref
        .read(authRepositoryProvider)
        .updateAvatar(
          bytes: bytes,
          filename: filename,
          contentType: contentType,
        );
    if (!_flowGate.isStale(generation) && ref.mounted) {
      state = AsyncData(AuthSignedIn(profile: profile));
    }
  }

  Future<void> syncLocaleToServerIfSignedIn(Locale? locale) async {
    final cur = state.value;
    if (cur is! AuthSignedIn) return;
    final tag = locale?.toLanguageTag();
    if (tag == null) return;
    await updateProfile(UpdateProfileRequest(locale: tag));
  }

  void _cancelPkceTimeout() {
    _pkceTimeoutTimer?.cancel();
    _pkceTimeoutTimer = null;
  }
}

String? accountId(AuthState? auth) {
  if (auth is! AuthSignedIn) return null;
  final id = auth.profile.id.trim();
  return id.isEmpty ? null : id;
}
