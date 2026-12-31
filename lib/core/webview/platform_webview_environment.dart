/// Cross-platform entry for shared in-app WebView environment settings.
library;

import 'dart:io';

import 'package:enjoy_player/core/webview/linux_webview_environment.dart';
import 'package:enjoy_player/core/webview/webview_environment_bootstrap.dart';
import 'package:enjoy_player/core/webview/windows_webview_environment.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

export 'linux_webview_environment.dart' show ensureLinuxWebViewEnvironment;
export 'windows_webview_environment.dart'
    show ensureWindowsWebViewEnvironment, windowsWebViewUserDataFolder;

/// Resolves the shared WebView environment every [InAppWebView] must use.
///
/// Windows creates one shared WebView2 environment and Linux one shared
/// WPE WebKit environment (each cached per process — a failure is final for
/// the session and resolves to null); other platforms resolve synchronously
/// to a cached null future so repeated callers always receive the same
/// instance.
Future<WebViewEnvironment?> ensureAppWebViewEnvironment() {
  if (Platform.isWindows) return ensureWindowsWebViewEnvironment();
  if (Platform.isLinux) return ensureLinuxWebViewEnvironment();
  return unsupportedWebViewEnvironment;
}
