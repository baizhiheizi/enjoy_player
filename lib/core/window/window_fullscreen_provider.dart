/// Riverpod notifier for OS window fullscreen state.
library;

import 'dart:async';

import 'package:enjoy_player/core/window/desktop_window.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:window_manager/window_manager.dart';

part 'window_fullscreen_provider.g.dart';

/// Tracks and controls the OS fullscreen state of the application window.
///
/// Listens to [WindowListener] callbacks so that the UI stays in sync even
/// when the user toggles fullscreen via OS mechanisms (e.g. F11 at OS level,
/// title-bar buttons on macOS, Windows keyboard shortcuts).
@Riverpod(keepAlive: true)
class WindowFullscreen extends _$WindowFullscreen with WindowListener {
  @override
  bool build() {
    if (!isDesktop) return false;

    windowManager.addListener(this);
    ref.onDispose(() => windowManager.removeListener(this));

    unawaited(
      getWindowFullscreen().then((v) {
        if (!ref.mounted) return;
        if (state != v) state = v;
      }),
    );

    return false;
  }

  @override
  void onWindowEnterFullScreen() => state = true;

  @override
  void onWindowLeaveFullScreen() => state = false;

  Future<void> setFullscreen(bool value) async {
    await setWindowFullscreen(value);
    if (!ref.mounted) return;
    state = value;
  }

  Future<void> toggle() => setFullscreen(!state);
}
