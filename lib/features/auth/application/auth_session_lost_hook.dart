/// Container-scoped callback decoupling `authRepositoryProvider` from `authCtrlProvider`.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Allows `AuthRepository` to notify `AuthCtrl` when the session is lost
/// without importing `auth_controller.dart`.
final class AuthSessionLostHook {
  void Function()? _callback;

  void register(void Function() callback) {
    _callback = callback;
  }

  void clear(void Function() callback) {
    if (identical(_callback, callback)) {
      _callback = null;
    }
  }

  void notifyLost() {
    _callback?.call();
  }
}

final authSessionLostHookProvider = Provider<AuthSessionLostHook>(
  (ref) => AuthSessionLostHook(),
);
