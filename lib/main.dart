import 'dart:async';
import 'dart:ui';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kDebugMode, kProfileMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logging/logging.dart';
import 'package:material_ui/material_ui.dart';
import 'package:window_manager/window_manager.dart';

import 'app.dart';
import 'app_composition_overrides.dart';
import 'core/logging/log.dart';
import 'core/logging/setup_logging.dart';
import 'core/network/proxy/proxy_http_overrides.dart';
import 'core/network/proxy/proxy_providers.dart';
import 'core/platform/espeak_android_provisioner.dart';
import 'core/platform/linux_url_scheme_handler.dart';
import 'core/recovery/widget_error_surface.dart';
import 'core/riverpod/app_provider_observer.dart';
import 'core/riverpod/app_retry_policy.dart';
import 'core/webview/platform_webview_environment.dart';
import 'core/window/desktop_window.dart';

final Logger _bootstrapLog = logNamed('bootstrap');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  _installFrameworkErrorHandlers();
  if (!kDebugMode) {
    installReleaseWidgetErrorBuilder();
  }
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  await setupAppLogging();
  final proxyCoordinator = installSystemProxyOverrides();
  if (defaultTargetPlatform == TargetPlatform.windows) {
    unawaited(ensureWindowsWebViewEnvironment());
  }
  if (defaultTargetPlatform == TargetPlatform.linux) {
    unawaited(ensureLinuxWebViewEnvironment());
  }
  if (defaultTargetPlatform == TargetPlatform.android) {
    unawaited(_provisionAndroidEspeak());
  }
  if (defaultTargetPlatform == TargetPlatform.linux) {
    unawaited(ensureEnjoyplayerSchemeHandler());
  }

  if (defaultTargetPlatform == TargetPlatform.windows ||
      defaultTargetPlatform == TargetPlatform.macOS ||
      defaultTargetPlatform == TargetPlatform.linux) {
    unawaited(_configureDesktopWindow());
  }

  final child =
      (defaultTargetPlatform == TargetPlatform.windows &&
          (kDebugMode || kProfileMode))
      ? const ExcludeSemantics(child: EnjoyApp())
      : const EnjoyApp();
  runApp(
    ProviderScope(
      observers: const [AppProviderObserver()],
      retry: appProviderRetryPolicy,
      overrides: [
        systemProxyCoordinatorProvider.overrideWith((ref) {
          ref.onDispose(proxyCoordinator.dispose);
          return proxyCoordinator;
        }),
        ...buildAppCompositionOverrides(),
      ],
      child: child,
    ),
  );
}

Future<void> _configureDesktopWindow() async {
  try {
    await windowManager.ensureInitialized();
    await windowManager.setMinimumSize(desktopMinimumWindowSize());
    await windowManager.waitUntilReadyToShow(const WindowOptions(), () async {
      await windowManager.show();
      await windowManager.focus();
    });
  } on Object catch (e, st) {
    _bootstrapLog.warning('desktop window setup failed', e, st);
  }
}

/// eSpeak-NG provisioning runs off the startup critical path; alignment
/// stays fail-closed (`spokenReferenceUnavailable`) until the provisioner
/// pins the resolved paths.
Future<void> _provisionAndroidEspeak() async {
  try {
    await ensureAndroidEspeakRuntime();
  } on Object catch (e, st) {
    _bootstrapLog.warning('eSpeak provisioning failed', e, st);
  }
}

void _installFrameworkErrorHandlers() {
  FlutterError.onError = (FlutterErrorDetails details) {
    _bootstrapLog.severe(
      'FlutterError: ${details.exceptionAsString()}',
      details.exception,
      details.stack,
    );
    FlutterError.presentError(details);
  };
  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    _bootstrapLog.severe('PlatformDispatcher error', error, stack);
    return true;
  };
}
