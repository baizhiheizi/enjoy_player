import 'dart:async';

import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/update_profile_request.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../fixtures/test_api_client.dart';

/// Stub [AuthCtrl] returning a configurable [AuthState] without storage or IO.
class FakeAuthCtrl extends AuthCtrl {
  FakeAuthCtrl([
    this._initial = const AuthSignedOut(),
    this._deleteError,
    this._deleteCompleter,
    this._updateProfileError,
    this._signOutOnSessionRevoked = false,
  ]);

  FakeAuthCtrl.signedIn({
    UserProfile profile = kTestUserProfile,
    this._deleteError,
    this._deleteCompleter,
    this._updateProfileError,
    this._signOutOnSessionRevoked = false,
  }) : _initial = AuthSignedIn(profile: profile);

  FakeAuthCtrl.signedOut()
    : _initial = const AuthSignedOut(),
      _deleteError = null,
      _deleteCompleter = null,
      _updateProfileError = null,
      _signOutOnSessionRevoked = false;

  AuthState _initial;
  final Object? _deleteError;
  final Completer<void>? _deleteCompleter;
  final Object? _updateProfileError;
  final bool _signOutOnSessionRevoked;

  int _refreshCount = 0;
  int _deleteCalls = 0;
  UpdateProfileRequest? _lastUpdateRequest;

  int refreshCount() => _refreshCount;
  int deleteCalls() => _deleteCalls;
  UpdateProfileRequest? lastUpdateRequest() => _lastUpdateRequest;

  @override
  Future<AuthState> build() async => _initial;

  void emit(AuthState next) {
    _initial = next;
    state = AsyncData<AuthState>(next);
  }

  void switchTo(String userId, {String? email, String? name}) {
    emit(
      AuthSignedIn(
        profile: UserProfile(
          id: userId,
          email: email ?? '$userId@example.com',
          name: name ?? userId,
        ),
      ),
    );
  }

  void forceSignOut() {
    emit(const AuthSignedOut());
  }

  @override
  Future<void> refreshProfile() async {
    _refreshCount++;
  }

  @override
  Future<void> updateProfile(UpdateProfileRequest request) async {
    _lastUpdateRequest = request;
    final error = _updateProfileError;
    if (error != null) throw error;
    final current = state.value ?? _initial;
    if (current is AuthSignedIn) {
      emit(AuthSignedIn(profile: current.profile.copyWith(name: request.name)));
    }
  }

  @override
  Future<void> deleteAccount() async {
    _deleteCalls++;
    final gate = _deleteCompleter;
    if (gate != null) await gate.future;
    final error = _deleteError;
    if (error != null) {
      if (_signOutOnSessionRevoked &&
          error is AuthFailure &&
          error.code == AuthFailureCode.sessionRevoked) {
        emit(const AuthSignedOut());
      }
      throw error;
    }
    emit(const AuthSignedOut());
  }
}
