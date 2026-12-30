import 'dart:io';

import 'package:drift/native.dart';
import 'package:enjoy_player/app.dart';
import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/core/routing/app_router.dart';
import 'package:enjoy_player/core/routing/route_paths.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/discover/application/discover_providers.dart';
import 'package:enjoy_player/features/discover/domain/discover_channel.dart';
import 'package:enjoy_player/features/discover/presentation/discover_screen.dart';
import 'package:enjoy_player/features/library/application/library_media_provider.dart';
import 'package:enjoy_player/features/library/domain/media.dart';
import 'package:enjoy_player/features/library/presentation/home_screen.dart';
import 'package:enjoy_player/features/library/presentation/library_screen.dart';
import 'package:enjoy_player/features/player/application/linux_desktop_player_integration.dart';
import 'package:enjoy_player/features/player/application/player_engine_test_double_provider.dart';
import 'package:enjoy_player/features/sync/application/sync_controller.dart';
import 'package:enjoy_player/features/sync/application/sync_providers.dart';
import 'package:enjoy_player/features/update/application/update_controller.dart';
import 'package:enjoy_player/features/update/domain/update_types.dart';
import 'package:enjoy_player/shell/root_shell.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

import '../test/fakes/fake_app_preferences_ctrl.dart';
import '../test/fakes/fake_auth_ctrl.dart';
import '../test/helpers/temp_dir_cleanup.dart';
import '../test/support/fake_player_engine.dart';
import '../test/support/test_path_provider.dart';

ThemeData _smokeTheme() {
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

class _NoopUpdateCtrl extends UpdateCtrl {
  @override
  UpdateCheckResult? build() => null;

  @override
  Future<void> bootstrap() async {}
}

class _NoopSyncCtrl extends SyncCtrl {
  @override
  int build() => 0;
}

class _NoopDiscoverScheduler extends DiscoverFeedRefreshScheduler {
  @override
  int build() => 0;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('cold-starts EnjoyApp offline and navigates shell branches', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({});
    PackageInfo.setMockInitialValues(
      appName: 'Enjoy Player',
      packageName: 'com.enjoy.player.smoke',
      version: '0.13.0',
      buildNumber: '22',
      buildSignature: 'smoke',
    );

    final root = Directory.systemTemp.createTempSync('enjoy_integration_smoke');
    final originalPathProvider = PathProviderPlatform.instance;
    PathProviderPlatform.instance = TestPathProvider(root.path);

    final db = AppDatabase(executor: NativeDatabase.memory());
    final fakeEngine = FakePlayerEngine();

    addTearDown(() async {
      PathProviderPlatform.instance = originalPathProvider;
      await fakeEngine.dispose();
      await db.close();
      deleteTempDir(root);
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          deviceGlobalAppDatabaseProvider.overrideWithValue(db),
          appDatabaseProvider.overrideWithValue(db),
          authCtrlProvider.overrideWith(
            () => FakeAuthCtrl(const AuthSignedOut()),
          ),
          appPreferencesCtrlProvider.overrideWith(FakeAppPreferencesCtrl.new),
          updateCtrlProvider.overrideWith(_NoopUpdateCtrl.new),
          syncCtrlProvider.overrideWith(_NoopSyncCtrl.new),
          linuxDesktopIntegrationProvider.overrideWith((ref) {}),
          discoverFeedRefreshSchedulerProvider.overrideWith(
            _NoopDiscoverScheduler.new,
          ),
          playerEngineTestDoubleProvider.overrideWithValue(fakeEngine),
          syncEnqueueProvider.overrideWithValue((_, _, _) async {}),
          libraryHomeRecentsProvider.overrideWith(
            (ref) => Stream<List<Media>>.value(const []),
          ),
          libraryFilteredListsProvider.overrideWith(
            (ref) => Stream.value((audio: <Media>[], video: <Media>[])),
          ),
          discoverSubscriptionsProvider.overrideWith(
            (ref) => Stream<List<DiscoverChannel>>.value(const []),
          ),
        ],
        child: const EnjoyApp(themeBuilder: _smokeTheme),
      ),
    );

    Future<void> pumpUntilVisible(Type screenType) async {
      final finder = find.byType(screenType);
      const maxSteps = 50;
      for (var i = 0; i < maxSteps; i++) {
        if (finder.evaluate().isNotEmpty) break;
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(finder, findsOneWidget);
    }

    await tester.pump();
    await pumpUntilVisible(HomeScreen);

    expect(find.byType(EnjoyApp), findsOneWidget);
    expect(find.byType(MaterialApp), findsOneWidget);
    expect(find.byType(RootShell), findsOneWidget);

    final container = ProviderScope.containerOf(
      tester.element(find.byType(RootShell)),
    );
    final router = container.read(appRouterProvider);
    expect(router.state.uri.path, AppRoutes.home);

    for (final (target, screenType) in [
      (AppRoutes.library, LibraryScreen),
      (AppRoutes.discover, DiscoverScreen),
      (AppRoutes.home, HomeScreen),
    ]) {
      router.go(target);
      await tester.pump();
      await pumpUntilVisible(screenType);
      expect(router.state.uri.path, target);
      expect(find.byType(RootShell), findsOneWidget);
    }

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}
