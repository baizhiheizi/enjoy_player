import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:enjoy_player/app.dart';
import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/core/routing/app_router.dart';
import 'package:enjoy_player/core/routing/route_paths.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/omarchy_palette.dart';
import 'package:enjoy_player/core/theme/omarchy_theme_watcher.dart';
import 'package:enjoy_player/core/theme/widgets/skeleton.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/presentation/auth_deep_link_listener.dart';
import 'package:enjoy_player/features/discover/application/discover_providers.dart';
import 'package:enjoy_player/features/player/application/linux_desktop_player_integration.dart';
import 'package:enjoy_player/features/player/application/player_engine_test_double_provider.dart';
import 'package:enjoy_player/features/sync/application/sync_controller.dart';
import 'package:enjoy_player/features/update/application/update_controller.dart';
import 'package:enjoy_player/features/update/domain/update_types.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

import 'helpers/temp_dir_cleanup.dart';
import 'support/fake_player_engine.dart';
import 'support/test_path_provider.dart';

ThemeData _testTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF7B61FF),
    brightness: Brightness.dark,
  );
  return ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    brightness: Brightness.dark,
    extensions: [EnjoyThemeTokens.build(scheme)],
  );
}

class _SignedOutAuthCtrl extends AuthCtrl {
  @override
  Future<AuthState> build() async => const AuthSignedOut();
}

class _NoopUpdateCtrl extends UpdateCtrl {
  @override
  UpdateCheckResult? build() => null;

  @override
  Future<void> bootstrap() async {}
}

class _ControlledPrefsCtrl extends AppPreferencesCtrl {
  _ControlledPrefsCtrl(this._completer);

  final Completer<AppPreferencesState> _completer;

  @override
  Future<AppPreferencesState> build() => _completer.future;
}

class _CountingSyncCtrl extends SyncCtrl {
  _CountingSyncCtrl(this._onBuild);

  final void Function() _onBuild;

  @override
  int build() {
    _onBuild();
    return 0;
  }
}

class _CountingDiscoverScheduler extends DiscoverFeedRefreshScheduler {
  _CountingDiscoverScheduler(this._onBuild);

  final void Function() _onBuild;

  @override
  int build() {
    _onBuild();
    return 0;
  }
}

class _MutablePrefsCtrl extends AppPreferencesCtrl {
  _MutablePrefsCtrl(this._initial);

  final AppPreferencesState _initial;

  @override
  Future<AppPreferencesState> build() async => _initial;

  void emit(AsyncValue<AppPreferencesState> next) {
    state = next;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'EnjoyApp keeps one MaterialApp.router instance across loading to ready and wires purge + bootstrap providers',
    (tester) async {
      FlutterSecureStorage.setMockInitialValues({});
      PackageInfo.setMockInitialValues(
        appName: 'Enjoy Player',
        packageName: 'com.enjoy.player.test',
        version: '0.13.0',
        buildNumber: '22',
        buildSignature: 'test',
      );

      final root = Directory.systemTemp.createTempSync(
        'enjoy_app_single_router',
      );
      PathProviderPlatform.instance = TestPathProvider(root.path);

      final db = AppDatabase(executor: NativeDatabase.memory());
      final fakeEngine = FakePlayerEngine();
      final prefsCompleter = Completer<AppPreferencesState>();
      var purgeReads = 0;
      var syncReads = 0;
      var linuxReads = 0;
      var discoverReads = 0;

      addTearDown(() async {
        await fakeEngine.dispose();
        await db.close();
        deleteTempDir(root);
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            deviceGlobalAppDatabaseProvider.overrideWithValue(db),
            appDatabaseProvider.overrideWithValue(db),
            authCtrlProvider.overrideWith(_SignedOutAuthCtrl.new),
            appPreferencesCtrlProvider.overrideWith(
              () => _ControlledPrefsCtrl(prefsCompleter),
            ),
            updateCtrlProvider.overrideWith(_NoopUpdateCtrl.new),
            playerEngineTestDoubleProvider.overrideWithValue(fakeEngine),
            accountAudioCachePurgeProvider.overrideWith((ref) {
              purgeReads++;
            }),
            syncCtrlProvider.overrideWith(
              () => _CountingSyncCtrl(() => syncReads++),
            ),
            linuxDesktopIntegrationProvider.overrideWith((ref) {
              linuxReads++;
            }),
            discoverFeedRefreshSchedulerProvider.overrideWith(
              () => _CountingDiscoverScheduler(() => discoverReads++),
            ),
          ],
          child: const EnjoyApp(themeBuilder: _testTheme),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(purgeReads, 1);
      expect(syncReads, 0);
      expect(linuxReads, 0);
      expect(discoverReads, 0);
      expect(find.byType(SkeletonAppBootstrap), findsOneWidget);
      final appStateDuringLoad = tester.state(find.byType(MaterialApp));
      final appWidgetDuringLoad = tester.widget<MaterialApp>(
        find.byType(MaterialApp),
      );
      expect(appWidgetDuringLoad.routerConfig, isNotNull);

      prefsCompleter.complete(AppPreferencesState.initial);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      final appStateAfterReady = tester.state(find.byType(MaterialApp));
      expect(identical(appStateDuringLoad, appStateAfterReady), isTrue);
      expect(syncReads, 1);
      expect(linuxReads, 1);
      expect(discoverReads, 1);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
  );

  test(
    'appLightThemeProvider and appDarkThemeProvider memoize across unrelated prefs reloads',
    () async {
      final prefsCtrl = _MutablePrefsCtrl(
        const AppPreferencesState(
          locale: Locale('en'),
          themeMode: ThemeMode.system,
        ),
      );
      final container = ProviderContainer(
        overrides: [
          appPreferencesCtrlProvider.overrideWith(() => prefsCtrl),
          omarchyPaletteProvider.overrideWith(
            (ref) => Stream<OmarchyPalette?>.value(null),
          ),
        ],
      );
      addTearDown(container.dispose);

      await container.read(appPreferencesCtrlProvider.future);
      final lightInitial = container.read(appLightThemeProvider);
      final darkInitial = container.read(appDarkThemeProvider);

      prefsCtrl.emit(
        const AsyncData(
          AppPreferencesState(
            locale: Locale('en'),
            learningLanguage: 'ja',
            themeMode: ThemeMode.system,
          ),
        ),
      );
      expect(
        identical(container.read(appLightThemeProvider), lightInitial),
        isTrue,
      );
      expect(
        identical(container.read(appDarkThemeProvider), darkInitial),
        isTrue,
      );

      prefsCtrl.emit(
        const AsyncData(
          AppPreferencesState(locale: Locale('en'), themeMode: ThemeMode.light),
        ),
      );
      expect(
        identical(
          container.read(appDarkThemeProvider),
          container.read(appLightThemeProvider),
        ),
        isTrue,
      );
    },
  );

  testWidgets(
    'desktop loading to ready keeps AuthDeepLinkListener mounted and dispatches initial checkout link once',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      FlutterSecureStorage.setMockInitialValues({});
      PackageInfo.setMockInitialValues(
        appName: 'Enjoy Player',
        packageName: 'com.enjoy.player.test',
        version: '0.13.0',
        buildNumber: '22',
        buildSignature: 'test',
      );

      final root = Directory.systemTemp.createTempSync(
        'enjoy_app_desktop_deeplink',
      );
      PathProviderPlatform.instance = TestPathProvider(root.path);

      final db = AppDatabase(executor: NativeDatabase.memory());
      final fakeEngine = FakePlayerEngine();
      final prefsCompleter = Completer<AppPreferencesState>();
      final linkStreamCtrl = StreamController<Uri>();
      var initialLinkCalls = 0;
      var creditsBuilds = 0;
      final router = GoRouter(
        initialLocation: AppRoutes.home,
        routes: [
          GoRoute(path: AppRoutes.home, builder: (_, _) => const Text('home')),
          GoRoute(
            path: AppRoutes.credits,
            builder: (_, _) {
              creditsBuilds++;
              return const Text('credits');
            },
          ),
        ],
      );

      addTearDown(() async {
        await linkStreamCtrl.close();
        router.dispose();
        await fakeEngine.dispose();
        await db.close();
        deleteTempDir(root);
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            deviceGlobalAppDatabaseProvider.overrideWithValue(db),
            appDatabaseProvider.overrideWithValue(db),
            appRouterProvider.overrideWithValue(router),
            authCtrlProvider.overrideWith(_SignedOutAuthCtrl.new),
            appPreferencesCtrlProvider.overrideWith(
              () => _ControlledPrefsCtrl(prefsCompleter),
            ),
            updateCtrlProvider.overrideWith(_NoopUpdateCtrl.new),
            playerEngineTestDoubleProvider.overrideWithValue(fakeEngine),
            syncCtrlProvider.overrideWith(() => _CountingSyncCtrl(() {})),
            linuxDesktopIntegrationProvider.overrideWith((ref) {}),
            discoverFeedRefreshSchedulerProvider.overrideWith(
              () => _CountingDiscoverScheduler(() {}),
            ),
          ],
          child: EnjoyApp(
            themeBuilder: _testTheme,
            initialLinkLoader: () async {
              initialLinkCalls++;
              return Uri.parse(
                'enjoyplayer://checkout/return?result=success&kind=credits_package',
              );
            },
            linkStream: linkStreamCtrl.stream,
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      final listenerDuringLoad = tester.state(
        find.byType(AuthDeepLinkListener),
      );
      expect(initialLinkCalls, 1);

      prefsCompleter.complete(AppPreferencesState.initial);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      final listenerAfterReady = tester.state(
        find.byType(AuthDeepLinkListener),
      );
      expect(identical(listenerDuringLoad, listenerAfterReady), isTrue);
      expect(initialLinkCalls, 1);
      expect(creditsBuilds, 1);
      expect(router.state.uri.path, AppRoutes.credits);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
  );
}
