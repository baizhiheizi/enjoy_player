import 'dart:async';

import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/update_profile_request.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../fixtures/test_api_client.dart';

/// Stub [AuthCtrl] returning a configurable [AuthState] without storage or IO.
class FakeAuthCtrl extends AuthCtrl {
  FakeAuthCtrl([
    this.initial = const AuthSignedOut(),
    this.deleteError,
    this.deleteCompleter,
    this.updateProfileError,
    this.signOutOnSessionRevoked = false,
  ]);

  FakeAuthCtrl.signedIn({
    UserProfile profile = kTestUserProfile,
    this.deleteError,
    this.deleteCompleter,
    this.updateProfileError,
    this.signOutOnSessionRevoked = false,
  }) : initial = AuthSignedIn(profile: profile);

  FakeAuthCtrl.signedOut()
    : initial = const AuthSignedOut(),
      deleteError = null,
      deleteCompleter = null,
      updateProfileError = null,
      signOutOnSessionRevoked = false;

  AuthState initial;
  Object? deleteError;
  Completer<void>? deleteCompleter;
  Object? updateProfileError;
  final bool signOutOnSessionRevoked;

  int refreshCount = 0;
  int deleteCalls = 0;
  UpdateProfileRequest? lastUpdateRequest;

  @override
  Future<AuthState> build() async => initial;

  void emit(AuthState next) {
    initial = next;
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
    refreshCount++;
  }

  @override
  Future<void> updateProfile(UpdateProfileRequest request) async {
    lastUpdateRequest = request;
    final error = updateProfileError;
    if (error != null) throw error;
    final current = state.value ?? initial;
    if (current is AuthSignedIn) {
      emit(AuthSignedIn(profile: current.profile.copyWith(name: request.name)));
    }
  }

  @override
  Future<void> deleteAccount() async {
    deleteCalls++;
    final gate = deleteCompleter;
    if (gate != null) await gate.future;
    final error = deleteError;
    if (error != null) {
      if (signOutOnSessionRevoked &&
          error is AuthFailure &&
          error.code == AuthFailureCode.sessionRevoked) {
        emit(const AuthSignedOut());
      }
      throw error;
    }
    emit(const AuthSignedOut());
  }
}
