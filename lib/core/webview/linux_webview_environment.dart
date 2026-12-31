/// Shared WPE WebKit environment with a writable user-data folder on Linux.
///
/// Without an explicit data folder the plugin falls back to a default location
/// that may not be writable inside self-contained artifacts (AppImage), so
/// YouTube playback loses cookies and sessions across runs.
library;

import 'dart:io';

import 'package:enjoy_player/core/webview/webview_environment_bootstrap.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

final _linuxBootstrap = WebViewEnvironmentBootstrap(
  platformMatches: () => Platform.isLinux,
  userDataFolderName: 'WPEWebView',
  logLabel: 'WPE WebView',
);

/// Starts (once per process) or joins the shared environment creation.
///
/// Returns the created environment, or null on other platforms / init
/// failure — callers must fall back to the plugin's default environment,
/// exactly as they would without this call.
Future<WebViewEnvironment?> ensureLinuxWebViewEnvironment() =>
    _linuxBootstrap.ensure();
