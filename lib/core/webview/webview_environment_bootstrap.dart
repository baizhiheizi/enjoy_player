/// Shared memoized desktop [WebViewEnvironment] bootstrap.
library;

import 'dart:io';

import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'package:enjoy_player/core/logging/log.dart';

final _log = logNamed('WebViewEnvironment');

/// Cached null future returned when the current host platform does not use a
/// dedicated shared [WebViewEnvironment].
final Future<WebViewEnvironment?> unsupportedWebViewEnvironment =
    Future<WebViewEnvironment?>.value(null);

typedef WebViewSupportDirectoryResolver = Future<Directory> Function();

typedef WebViewEnvironmentCreator =
    Future<WebViewEnvironment?> Function(WebViewEnvironmentSettings settings);

/// Memoizes one per-process [WebViewEnvironment] backed by a writable folder
/// under the application support directory.
final class WebViewEnvironmentBootstrap {
  WebViewEnvironmentBootstrap({
    required bool Function() platformMatches,
    required String userDataFolderName,
    required String logLabel,
    WebViewSupportDirectoryResolver? resolveSupportDirectory,
    WebViewEnvironmentCreator? createEnvironment,
  }) : _platformMatches = platformMatches,
       _userDataFolderName = userDataFolderName,
       _logLabel = logLabel,
       _resolveSupportDirectory =
           resolveSupportDirectory ?? getApplicationSupportDirectory,
       _createEnvironment = createEnvironment ?? _defaultCreateEnvironment;

  final bool Function() _platformMatches;
  final String _userDataFolderName;
  final String _logLabel;
  final WebViewSupportDirectoryResolver _resolveSupportDirectory;
  final WebViewEnvironmentCreator _createEnvironment;

  Future<WebViewEnvironment?>? _future;
  String? _userDataFolder;

  /// Resolved user-data folder path once directory creation has completed.
  String? get userDataFolder => _userDataFolder;

  /// Starts (once per process) or joins the shared environment creation.
  ///
  /// Returns the created environment, or null on other platforms / init
  /// failure — callers must fall back to the plugin's default environment.
  Future<WebViewEnvironment?> ensure() {
    if (!_platformMatches()) return unsupportedWebViewEnvironment;
    return _future ??= _create();
  }

  Future<WebViewEnvironment?> _create() async {
    try {
      final support = await _resolveSupportDirectory();
      final folder = p.join(support.path, _userDataFolderName);
      await Directory(folder).create(recursive: true);
      _userDataFolder = folder;
      final environment = await _createEnvironment(
        WebViewEnvironmentSettings(userDataFolder: folder),
      );
      _log.info('$_logLabel environment ready userDataFolder=$folder');
      return environment;
    } on Object catch (e, st) {
      _log.warning('$_logLabel environment creation failed', e, st);
      return null;
    }
  }
}

Future<WebViewEnvironment?> _defaultCreateEnvironment(
  WebViewEnvironmentSettings settings,
) => WebViewEnvironment.create(settings: settings);
