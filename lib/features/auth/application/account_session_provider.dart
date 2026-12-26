/// Account-identity session generation and signed-in leaf projection.
library;

import 'dart:async';

import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:enjoy_player/core/riverpod/async_value_x.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';

part 'account_session_provider.g.dart';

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
