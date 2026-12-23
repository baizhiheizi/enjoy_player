/// Sign-in, profile fetch, and session lifecycle.
library;

import 'dart:async';

import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform;
import 'package:material_ui/material_ui.dart';
import 'package:logging/logging.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/platform/linux_url_scheme_handler.dart';
import 'package:enjoy_player/core/riverpod/async_value_x.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/features/auth/data/apple_sign_in_service.dart';
import 'package:enjoy_player/features/auth/data/auth_repository.dart';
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
  int _flowGeneration = 0;

  @override
  Future<AuthState> build() async {
    ref.onDispose(_cancelPkceTimeout);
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
    _flowGeneration++;
    _cancelPkceTimeout();
    final current = state.valueOrNull;
    if (authFlowInProgress(current ?? const AuthSignedOut())) {
      state = const AsyncData(AuthSignedOut());
    }
  }

  Future<void> signInWithGoogle() async {
    final google = ref.read(googleSignInServiceProvider);
    final repo = ref.read(authRepositoryProvider);
    final gen = ++_flowGeneration;
    try {
      final idToken = await google.signInForIdToken();
      if (gen != _flowGeneration) return;
      if (idToken == null) return;
      final profile = await repo.signInGoogle(idToken: idToken);
      if (gen != _flowGeneration) return;
      state = AsyncData(AuthSignedIn(profile: profile));
    } on AuthFailure {
      if (gen != _flowGeneration) return;
      rethrow;
    } catch (e, st) {
      if (gen != _flowGeneration) return;
      _log.warning('google sign-in failed', e, st);
      throw AuthFailure('$e', code: AuthFailureCode.unknown);
    }
  }

  Future<void> signInWithApple() async {
    final apple = ref.read(appleSignInServiceProvider);
    final repo = ref.read(authRepositoryProvider);
    final gen = ++_flowGeneration;
    try {
      final credentials = await apple.signIn();
      if (gen != _flowGeneration) return;
      if (credentials == null) return;
      final profile = await repo.signInApple(
        identityToken: credentials.identityToken,
        authorizationCode: credentials.authorizationCode,
        fullName: credentials.fullName,
      );
      if (gen != _flowGeneration) return;
      state = AsyncData(AuthSignedIn(profile: profile));
    } on SignInWithAppleAuthorizationException catch (e) {
      if (e.code == AuthorizationErrorCode.canceled) return;
      if (gen != _flowGeneration) return;
      _log.warning(
        'apple sign-in authorization failed: ${e.code} ${e.message}',
      );
      throw AuthFailure(e.message, code: AuthFailureCode.invalidCredentials);
    } on AuthFailure {
      rethrow;
    } catch (e, st) {
      if (gen != _flowGeneration) return;
      _log.warning('apple sign-in failed', e, st);
      throw AuthFailure('$e', code: AuthFailureCode.unknown);
    }
  }

  Future<void> sendOtp({required String email}) async {
    final repo = ref.read(authRepositoryProvider);
    final gen = ++_flowGeneration;
    _cancelPkceTimeout();
    final response = await repo.sendOtp(email: email);
    if (gen != _flowGeneration) return;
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
    final current = state.valueOrNull;
    if (current is! AuthAwaitingOtp) {
      throw const AuthFailure('No OTP sign-in in progress');
    }
    final repo = ref.read(authRepositoryProvider);
    final gen = ++_flowGeneration;
    final profile = await repo.verifyOtp(
      requestId: current.requestId,
      email: current.email,
      code: code,
    );
    if (gen != _flowGeneration) return;
    state = AsyncData(AuthSignedIn(profile: profile));
  }

  Future<void> resendOtp() async {
    final current = state.valueOrNull;
    if (current is! AuthAwaitingOtp) return;
    await sendOtp(email: current.email);
  }

  Future<void> startWebPkceSignIn() async {
    final repo = ref.read(authRepositoryProvider);
    final gen = ++_flowGeneration;
    _cancelPkceTimeout();
    final pkce = generatePkcePair();
    final oauthState = generateOAuthState();
    final redirectUri = authPkceRedirectUri();
    final authorizeUri = await repo.buildPkceAuthorizeUri(
      redirectUri: redirectUri,
      codeChallenge: pkce.challenge,
      state: oauthState,
    );
    if (gen != _flowGeneration) return;
    state = AsyncData(
      AuthSigningInWebPkce(
        oauthState: oauthState,
        codeVerifier: pkce.verifier,
        redirectUri: redirectUri,
        startedAt: DateTime.now(),
      ),
    );
    _pkceTimeoutTimer = Timer(_pkceFlowTimeout, () {
      if (gen != _flowGeneration) return;
      final s = state.valueOrNull;
      if (s is AuthSigningInWebPkce) {
        state = const AsyncData(AuthSignedOut());
      }
    });
    if (defaultTargetPlatform == TargetPlatform.linux) {
      await ensureEnjoyplayerSchemeHandler();
    }
    final launched = await launchUrl(
      authorizeUri,
      mode: LaunchMode.externalApplication,
    );
    if (!launched) {
      if (gen != _flowGeneration) return;
      _cancelPkceTimeout();
      state = const AsyncData(AuthSignedOut());
      throw const AuthFailure('Could not open sign-in browser');
    }
  }

  Future<void> handleAuthCallbackUri(Uri uri) async {
    final current = state.valueOrNull;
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
    final gen = _flowGeneration;
    final repo = ref.read(authRepositoryProvider);
    try {
      final profile = await repo.exchangePkceCode(
        code: parsed.code,
        codeVerifier: current.codeVerifier,
        redirectUri: current.redirectUri,
      );
      if (gen != _flowGeneration) return;
      _cancelPkceTimeout();
      state = AsyncData(AuthSignedIn(profile: profile));
    } on AuthFailure {
      if (gen != _flowGeneration) return;
      _cancelPkceTimeout();
      state = const AsyncData(AuthSignedOut());
      rethrow;
    } catch (e, st) {
      if (gen != _flowGeneration) return;
      _cancelPkceTimeout();
      state = const AsyncData(AuthSignedOut());
      _log.warning('web PKCE callback failed', e, st);
      throw AuthFailure('$e', code: AuthFailureCode.unknown);
    }
  }

  Future<void> signOut() async {
    _flowGeneration++;
    _cancelPkceTimeout();
    final repo = ref.read(authRepositoryProvider);
    String? refreshToken;
    try {
      refreshToken = await repo.readRefreshToken();
    } catch (e, st) {
      _log.warning('failed to read refresh token before sign-out', e, st);
    }
    await repo.clearSession();
    state = const AsyncData(AuthSignedOut());
    unawaited(repo.revokeRefreshTokenBestEffort(refreshToken));
    try {
      await ref.read(googleSignInServiceProvider).signOut();
    } catch (e, st) {
      _log.warning('google sign-out failed after session cleared', e, st);
    }
  }

  /// Permanently deletes the signed-in account and wipes local session state
  /// only after the server confirms deletion.
  Future<void> deleteAccount() async {
    final current = state.valueOrNull;
    if (current is! AuthSignedIn) {
      throw const AuthFailure(
        'Not signed in',
        code: AuthFailureCode.sessionRevoked,
      );
    }
    final userId = current.profile.id;
    final generation = _flowGeneration;
    final repo = ref.read(authRepositoryProvider);
    try {
      await repo.deleteAccount();
    } on AuthFailure catch (e) {
      if (e.code == AuthFailureCode.sessionRevoked &&
          generation == _flowGeneration &&
          ref.mounted) {
        _flowGeneration++;
        _cancelPkceTimeout();
        state = const AsyncData(AuthSignedOut());
      }
      rethrow;
    }
    final isCurrentFlow = generation == _flowGeneration && ref.mounted;
    if (isCurrentFlow) {
      _flowGeneration++;
      _cancelPkceTimeout();
      state = const AsyncData(AuthSignedOut());
    }
    final activeUserId = ref.mounted ? accountId(state.valueOrNull) : null;
    if (activeUserId != userId) {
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
    final cur = state.valueOrNull;
    if (cur is! AuthSignedIn) return;
    final generation = _flowGeneration;
    final profile = await ref.read(authRepositoryProvider).fetchProfile();
    if (generation == _flowGeneration && ref.mounted) {
      state = AsyncData(AuthSignedIn(profile: profile));
    }
  }

  Future<void> updateProfile(UpdateProfileRequest request) async {
    final cur = state.valueOrNull;
    if (cur is! AuthSignedIn) {
      throw const AuthFailure(
        'Not signed in',
        code: AuthFailureCode.sessionRevoked,
      );
    }
    final generation = _flowGeneration;
    final profile = await ref
        .read(authRepositoryProvider)
        .updateProfile(request);
    if (generation == _flowGeneration && ref.mounted) {
      state = AsyncData(AuthSignedIn(profile: profile));
    }
  }

  Future<void> updateAvatar({
    required List<int> bytes,
    required String filename,
    String? contentType,
  }) async {
    final cur = state.valueOrNull;
    if (cur is! AuthSignedIn) {
      throw const AuthFailure(
        'Not signed in',
        code: AuthFailureCode.sessionRevoked,
      );
    }
    final generation = _flowGeneration;
    final profile = await ref
        .read(authRepositoryProvider)
        .updateAvatar(
          bytes: bytes,
          filename: filename,
          contentType: contentType,
        );
    if (generation == _flowGeneration && ref.mounted) {
      state = AsyncData(AuthSignedIn(profile: profile));
    }
  }

  Future<void> syncLocaleToServerIfSignedIn(Locale? locale) async {
    final cur = state.valueOrNull;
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

/// Whether the session is signed in, leaf-scoped off [AuthCtrl] so
/// profile refreshes (credits, avatar, name) do not rebuild consumers —
/// one definition of the projection instead of a `select` per call site
/// (issue #827 C1).
@Riverpod(keepAlive: true)
bool authIsSignedIn(Ref ref) =>
    ref.watch(authCtrlProvider).valueOrNull is AuthSignedIn;

final class AccountSession {
  AccountSession(this.userId, {this.epoch = 0});
  final String? userId;
  final int epoch;
  final _end = Completer<void>();
  Future<void> get ended => _end.future;
  bool get isCurrent => !_end.isCompleted;
  void _close() {
    if (isCurrent) _end.complete();
  }

  AccountSession transition(String? next) {
    if (next == userId) return this;
    _close();
    return AccountSession(next, epoch: epoch + 1);
  }
}

String? accountId(AuthState? auth) {
  if (auth is! AuthSignedIn) return null;
  final id = auth.profile.id.trim();
  return id.isEmpty ? null : id;
}

@Riverpod(keepAlive: true)
class AccountSessionCtrl extends _$AccountSessionCtrl {
  @override
  AccountSession build() {
    var current = AccountSession(
      accountId(ref.read(authCtrlProvider).valueOrNull),
    );
    ref.onDispose(() => current._close());
    ref.listen(authCtrlProvider, (_, next) {
      if (next.isLoading && !next.hasValue) return;
      final updated = current.transition(accountId(next.valueOrNull));
      if (identical(updated, current)) return;
      current = updated;
      state = updated;
    });
    return current;
  }
}
