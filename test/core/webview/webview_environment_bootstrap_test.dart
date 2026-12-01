import 'dart:async';
import 'dart:io';

import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';
import 'package:path/path.dart' as p;

import 'package:enjoy_player/core/webview/platform_webview_environment.dart';
import 'package:enjoy_player/core/webview/webview_environment_bootstrap.dart';

class _FakeWebViewEnvironment implements WebViewEnvironment {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  test(
    'non-matching platform returns cached null future without side effects',
    () async {
      var resolveCalls = 0;
      var createCalls = 0;
      final bootstrap = WebViewEnvironmentBootstrap(
        platformMatches: () => false,
        userDataFolderName: 'WebView2',
        logLabel: 'WebView2',
        resolveSupportDirectory: () async {
          resolveCalls++;
          return Directory.systemTemp;
        },
        createEnvironment: (_) async {
          createCalls++;
          return _FakeWebViewEnvironment();
        },
      );

      final first = bootstrap.ensure();
      final second = bootstrap.ensure();

      expect(identical(first, unsupportedWebViewEnvironment), isTrue);
      expect(identical(second, unsupportedWebViewEnvironment), isTrue);
      expect(await first, isNull);
      expect(bootstrap.userDataFolder, isNull);
      expect(resolveCalls, 0);
      expect(createCalls, 0);
    },
  );

  test(
    'matching platform creates folder, memoizes environment, and logs info',
    () async {
      final tempRoot = await Directory.systemTemp.createTemp(
        'enjoy_webview_bootstrap_',
      );
      addTearDown(() async {
        if (tempRoot.existsSync()) {
          await tempRoot.delete(recursive: true);
        }
      });

      final created = _FakeWebViewEnvironment();
      final createCompleter = Completer<WebViewEnvironment?>();
      WebViewEnvironmentSettings? capturedSettings;
      var createCalls = 0;

      final records = <LogRecord>[];
      final logger = Logger('WebViewEnvironment');
      final sub = logger.onRecord.listen(records.add);
      addTearDown(sub.cancel);

      final bootstrap = WebViewEnvironmentBootstrap(
        platformMatches: () => true,
        userDataFolderName: 'WPEWebView',
        logLabel: 'WPE WebView',
        resolveSupportDirectory: () async => tempRoot,
        createEnvironment: (settings) {
          createCalls++;
          capturedSettings = settings;
          return createCompleter.future;
        },
      );

      final first = bootstrap.ensure();
      final second = bootstrap.ensure();
      expect(identical(first, second), isTrue);

      createCompleter.complete(created);
      final results = await Future.wait([first, second]);

      final expectedFolder = p.join(tempRoot.path, 'WPEWebView');
      expect(identical(results[0], created), isTrue);
      expect(identical(results[1], created), isTrue);
      expect(createCalls, 1);
      expect(Directory(expectedFolder).existsSync(), isTrue);
      expect(capturedSettings?.userDataFolder, expectedFolder);
      expect(bootstrap.userDataFolder, expectedFolder);
      expect(
        records.any(
          (r) =>
              r.level == Level.INFO &&
              r.message ==
                  'WPE WebView environment ready userDataFolder=$expectedFolder',
        ),
        isTrue,
      );
    },
  );

  test(
    'creation failure returns null, logs warning, and memoizes failure',
    () async {
      final tempRoot = await Directory.systemTemp.createTemp(
        'enjoy_webview_bootstrap_fail_',
      );
      addTearDown(() async {
        if (tempRoot.existsSync()) {
          await tempRoot.delete(recursive: true);
        }
      });

      var createCalls = 0;
      final records = <LogRecord>[];
      final sub = Logger('WebViewEnvironment').onRecord.listen(records.add);
      addTearDown(sub.cancel);

      final bootstrap = WebViewEnvironmentBootstrap(
        platformMatches: () => true,
        userDataFolderName: 'WebView2',
        logLabel: 'WebView2',
        resolveSupportDirectory: () async => tempRoot,
        createEnvironment: (_) async {
          createCalls++;
          throw StateError('plugin init failed');
        },
      );

      expect(await bootstrap.ensure(), isNull);
      expect(await bootstrap.ensure(), isNull);
      expect(createCalls, 1);
      expect(bootstrap.userDataFolder, p.join(tempRoot.path, 'WebView2'));
      expect(
        records.any(
          (r) =>
              r.level == Level.WARNING &&
              r.message == 'WebView2 environment creation failed',
        ),
        isTrue,
      );
    },
  );

  test(
    'support directory failure returns null and leaves folder unset',
    () async {
      final bootstrap = WebViewEnvironmentBootstrap(
        platformMatches: () => true,
        userDataFolderName: 'WebView2',
        logLabel: 'WebView2',
        resolveSupportDirectory: () async => throw StateError('no support dir'),
        createEnvironment: (_) async => _FakeWebViewEnvironment(),
      );

      expect(await bootstrap.ensure(), isNull);
      expect(bootstrap.userDataFolder, isNull);
    },
  );

  test('non-host platform entry point returns cached null future', () async {
    if (!Platform.isWindows) {
      final future = ensureWindowsWebViewEnvironment();
      expect(identical(future, unsupportedWebViewEnvironment), isTrue);
      expect(await future, isNull);
      expect(windowsWebViewUserDataFolder, isNull);
    }
    if (!Platform.isLinux) {
      final future = ensureLinuxWebViewEnvironment();
      expect(identical(future, unsupportedWebViewEnvironment), isTrue);
      expect(await future, isNull);
    }
  });
}
