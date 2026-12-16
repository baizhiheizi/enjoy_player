/// Thin helpers for OS-level window operations on desktop platforms only.
library;

import 'dart:io' show Platform;
import 'dart:ui' show Size;

import 'package:flutter/foundation.dart';
import 'package:window_manager/window_manager.dart';

const Size kDefaultDesktopMinWindowSize = Size(880, 560);
const Size kTilingDesktopMinWindowSize = Size(360, 480);

const Set<String> _kTilingWaylandDesktops = <String>{
  'hyprland',
  'sway',
  'niri',
  'river',
  'wlroots',
};

/// Whether the current platform is a desktop (Windows, macOS, Linux).
bool get isDesktop =>
    defaultTargetPlatform == TargetPlatform.windows ||
    defaultTargetPlatform == TargetPlatform.macOS ||
    defaultTargetPlatform == TargetPlatform.linux;

/// Whether the session runs on a Linux tiling Wayland compositor (such as
/// Hyprland on Omarchy).
bool isLinuxTilingDesktop({
  Map<String, String>? environment,
  bool? isLinuxOverride,
}) {
  final isLinux =
      isLinuxOverride ?? defaultTargetPlatform == TargetPlatform.linux;
  if (!isLinux) return false;
  final env = environment ?? Platform.environment;
  final hypr = env['HYPRLAND_INSTANCE_SIGNATURE'];
  if (hypr != null && hypr.isNotEmpty) return true;
  final xdgDesktop = env['XDG_CURRENT_DESKTOP'];
  if (xdgDesktop == null || xdgDesktop.isEmpty) return false;
  for (final token in xdgDesktop.split(':')) {
    if (_kTilingWaylandDesktops.contains(token.trim().toLowerCase())) {
      return true;
    }
  }
  return false;
}

/// Minimum window dimensions appropriate for the active desktop environment.
Size desktopMinimumWindowSize({
  Map<String, String>? environment,
  bool? isLinuxOverride,
}) {
  if (isLinuxTilingDesktop(
    environment: environment,
    isLinuxOverride: isLinuxOverride,
  )) {
    return kTilingDesktopMinWindowSize;
  }
  return kDefaultDesktopMinWindowSize;
}

/// Sets the window fullscreen state. No-op on non-desktop platforms.
Future<void> setWindowFullscreen(bool value) async {
  if (!isDesktop) return;
  await windowManager.setFullScreen(value);
}

/// Returns whether the window is currently fullscreen.
/// Always returns `false` on non-desktop platforms.
Future<bool> getWindowFullscreen() async {
  if (!isDesktop) return false;
  return windowManager.isFullScreen();
}
