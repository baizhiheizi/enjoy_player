/// Shared WebView2 environment with a writable user-data folder on Windows.
///
/// When `userDataFolder` is omitted, WebView2 defaults to a directory next to
/// the executable (`{exe}.WebView2`). That fails under `Program Files` (Inno
/// Setup installs), which breaks YouTube playback while portable builds still
/// work.
library;

import 'dart:io';

import 'package:enjoy_player/core/webview/webview_environment_bootstrap.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

final _windowsBootstrap = WebViewEnvironmentBootstrap(
  platformMatches: () => Platform.isWindows,
  userDataFolderName: 'WebView2',
  logLabel: 'WebView2',
);

/// Resolved user-data path when environment creation succeeded.
String? get windowsWebViewUserDataFolder => _windowsBootstrap.userDataFolder;

/// Starts (once per process) or joins the shared environment creation.
///
/// Returns the created environment, or null on other platforms / init
/// failure — callers must fall back to the plugin's default environment,
/// exactly as they would without this call.
Future<WebViewEnvironment?> ensureWindowsWebViewEnvironment() =>
    _windowsBootstrap.ensure();
