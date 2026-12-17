/// Stage readiness and attach coordination for [MediaKitPlayerEngine].
library;

import 'dart:async';

import 'package:flutter/foundation.dart' show Listenable, VoidCallback;

import 'package:enjoy_player/features/player/application/player_engine_constants.dart';

/// Coordinates native-backend arming and mounted video-stage attachment.
class MediaKitStageAttachHandle {
  bool _nativeBackendAllowed = false;
  final _ArmedSignal _armedSignal = _ArmedSignal();
  final Set<Object> _mountedStages = <Object>{};
  final Completer<void> _controllerAttached = Completer<void>();
  Completer<void>? _pendingStageWait;

  bool get nativeBackendAllowed => _nativeBackendAllowed;

  Listenable get nativeBackendAllowedListenable => _armedSignal;

  bool get isControllerAttached => _controllerAttached.isCompleted;

  void prepareNativeBackend() {
    _nativeBackendAllowed = true;
    _armedSignal.notify();
  }

  Object registerMountedStage() {
    final token = Object();
    _mountedStages.add(token);
    return token;
  }

  void unregisterMountedStage(Object token) {
    _mountedStages.remove(token);
    if (_mountedStages.isEmpty) {
      _completePendingStageWait();
    }
  }

  void markControllerAttached() {
    if (!_controllerAttached.isCompleted) {
      _controllerAttached.complete();
    }
    _completePendingStageWait();
  }

  Future<void> awaitAttached({
    Duration timeout = kVideoControllerAttachTimeout,
  }) async {
    if (_controllerAttached.isCompleted ||
        !_nativeBackendAllowed ||
        _mountedStages.isEmpty) {
      return;
    }
    final wait = _pendingStageWait ??= Completer<void>();
    try {
      await Future.any<void>([
        _controllerAttached.future,
        wait.future,
      ]).timeout(timeout, onTimeout: () {});
    } finally {
      if (identical(_pendingStageWait, wait)) {
        _pendingStageWait = null;
      }
    }
  }

  void dispose() {
    _completePendingStageWait();
  }

  void _completePendingStageWait() {
    final pending = _pendingStageWait;
    if (pending != null && !pending.isCompleted) {
      pending.complete();
    }
  }
}

class _ArmedSignal implements Listenable {
  final Set<VoidCallback> _listeners = <VoidCallback>{};

  @override
  void addListener(VoidCallback listener) => _listeners.add(listener);

  @override
  void removeListener(VoidCallback listener) => _listeners.remove(listener);

  void notify() {
    for (final listener in _listeners.toList(growable: false)) {
      listener();
    }
  }
}
