import 'dart:async';

import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/application/account_session_provider.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _userA = UserProfile(id: 'user-a', email: 'a@example.com', name: 'A');
const _userB = UserProfile(id: 'user-b', email: 'b@example.com', name: 'B');

class _MutableAuthCtrl extends AuthCtrl {
  _MutableAuthCtrl(this._initial);
  final AuthState _initial;
  Completer<AuthState>? nextBuild;

  @override
  Future<AuthState> build() {
    final pending = nextBuild;
    if (pending != null) {
      nextBuild = null;
      return pending.future;
    }
    return Future<AuthState>.value(_initial);
  }

  void emit(AsyncValue<AuthState> next) {
    state = next;
  }
}

void main() {
  test(
    'preserves session on authCtrlProvider reload and transient error with prior AuthSignedIn',
    () async {
      final authCtrl = _MutableAuthCtrl(const AuthSignedIn(profile: _userA));
      final container = ProviderContainer(
        overrides: [authCtrlProvider.overrideWith(() => authCtrl)],
      );
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      final initial = container.read(accountSessionCtrlProvider);
      expect(initial.userId, 'user-a');
      expect(initial.epoch, 0);
      expect(container.read(authIsSignedInProvider), isTrue);

      final reloadGate = Completer<AuthState>();
      authCtrl.nextBuild = reloadGate;
      container.invalidate(authCtrlProvider);
      await Future<void>.delayed(Duration.zero);

      final reloadState = container.read(authCtrlProvider);
      expect(reloadState.isLoading, isTrue);
      expect(reloadState.hasValue, isTrue);

      final duringReload = container.read(accountSessionCtrlProvider);
      expect(identical(duringReload, initial), isTrue);
      expect(duringReload.epoch, 0);
      expect(duringReload.isCurrent, isTrue);
      expect(container.read(authIsSignedInProvider), isTrue);

      reloadGate.completeError(StateError('transient'));
      await Future<void>.delayed(Duration.zero);

      final errorState = container.read(authCtrlProvider);
      expect(errorState.hasError, isTrue);
      expect(errorState.hasValue, isTrue);

      final duringError = container.read(accountSessionCtrlProvider);
      expect(identical(duringError, initial), isTrue);
      expect(duringError.epoch, 0);
      expect(duringError.isCurrent, isTrue);
      expect(container.read(authIsSignedInProvider), isTrue);

      authCtrl.emit(const AsyncData(AuthSignedOut()));
      final signedOut = container.read(accountSessionCtrlProvider);
      expect(signedOut.userId, isNull);
      expect(signedOut.epoch, 1);
      expect(initial.isCurrent, isFalse);
      expect(container.read(authIsSignedInProvider), isFalse);

      authCtrl.emit(const AsyncData(AuthSignedIn(profile: _userB)));
      final switched = container.read(accountSessionCtrlProvider);
      expect(switched.userId, 'user-b');
      expect(switched.epoch, 2);
      expect(signedOut.isCurrent, isFalse);
      expect(container.read(authIsSignedInProvider), isTrue);
    },
  );
}
