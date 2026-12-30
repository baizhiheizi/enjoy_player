import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../fixtures/test_api_client.dart';

/// Stub [AuthCtrl] returning a configurable [AuthState] without storage or IO.
class FakeAuthCtrl extends AuthCtrl {
  FakeAuthCtrl([this.initial = const AuthSignedOut()]);

  FakeAuthCtrl.signedIn({UserProfile profile = kTestUserProfile})
    : initial = AuthSignedIn(profile: profile);

  FakeAuthCtrl.signedOut() : initial = const AuthSignedOut();

  final AuthState initial;

  @override
  Future<AuthState> build() async => initial;

  void emit(AuthState next) {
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
}
