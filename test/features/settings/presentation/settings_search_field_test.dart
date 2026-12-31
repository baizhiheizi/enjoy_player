import 'package:drift/native.dart';
import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/settings/presentation/settings_screen.dart';
import 'package:enjoy_player/features/shadow_reading/application/recording_input_device_controller.dart';
import 'package:enjoy_player/features/sync/application/sync_providers.dart';
import 'package:enjoy_player/features/sync/domain/sync_queue_snapshot.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../../fakes/fakes.dart';

class _SignedOutAuthCtrl extends AuthCtrl {
  @override
  Future<AuthState> build() async => const AuthSignedOut();
}

class _StaticPrefsCtrl extends AppPreferencesCtrl {
  @override
  Future<AppPreferencesState> build() async => AppPreferencesState.initial;
}

/// Avoids real hardware/FFI microphone enumeration during widget tests,
/// which can hang or behave unpredictably outside a full Flutter engine.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;

  setUp(() {
    PackageInfo.setMockInitialValues(
      appName: 'Enjoy Player',
      packageName: 'com.enjoy.player.test',
      version: '0.3.1',
      buildNumber: '2',
      buildSignature: 'test',
    );
    db = AppDatabase(executor: NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  Future<AppLocalizations> pumpSettingsScreen(WidgetTester tester) async {
    tester.view.physicalSize = const Size(540, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF7B61FF),
      brightness: Brightness.dark,
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          deviceGlobalAppDatabaseProvider.overrideWithValue(db),
          appDatabaseProvider.overrideWithValue(db),
          authCtrlProvider.overrideWith(_SignedOutAuthCtrl.new),
          appPreferencesCtrlProvider.overrideWith(_StaticPrefsCtrl.new),
          recordingInputDeviceCtrlProvider.overrideWith(
            FakeRecordingInputDeviceCtrl.new,
          ),
          syncQueueSnapshotProvider.overrideWith(
            (ref) => Stream.value(
              const SyncQueueSnapshot(
                retryablePending: 0,
                permanentlyFailed: 0,
                detailItems: [],
              ),
            ),
          ),
          syncLastFullSyncAtProvider.overrideWith((ref) async => null),
        ],
        child: MaterialApp(
          theme: ThemeData(
            colorScheme: scheme,
            useMaterial3: true,
            brightness: Brightness.dark,
            extensions: [EnjoyThemeTokens.build(scheme)],
          ),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const SettingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return AppLocalizations.delegate.load(const Locale('en'));
  }

  testWidgets('typing a query filters rows; all sections always expanded', (
    tester,
  ) async {
    final l10n = await pumpSettingsScreen(tester);

    expect(find.text(l10n.settingsSectionSyncServices), findsOneWidget);
    expect(find.text(l10n.settingsAppearanceDisplayLanguage), findsNothing);

    await tester.enterText(find.byType(TextField), 'playground');
    await tester.pumpAndSettle();

    expect(find.text(l10n.settingsAiPlaygroundTileTitle), findsOneWidget);
    expect(find.text(l10n.settingsSectionSyncServices), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'a query matching nothing shows the no-results state with a working '
    'clear affordance that restores the prior view',
    (tester) async {
      final l10n = await pumpSettingsScreen(tester);

      await tester.enterText(
        find.byType(TextField),
        'zzz-nonexistent-setting-zzz',
      );
      await tester.pumpAndSettle();

      expect(find.text(l10n.settingsSearchNoResultsTitle), findsOneWidget);
      expect(find.text(l10n.settingsSectionSyncServices), findsNothing);

      await tester.tap(find.text(l10n.settingsSearchClear));
      await tester.pumpAndSettle();

      expect(find.text(l10n.settingsSearchNoResultsTitle), findsNothing);
      expect(find.text(l10n.settingsSectionSyncServices), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'a query matching only a gated-off section shows the no-results state',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      try {
        final l10n = await pumpSettingsScreen(tester);
        expect(find.text(l10n.hotkeysSectionKeyboard), findsNothing);

        await tester.enterText(find.byType(TextField), 'keyboard shortcuts');
        await tester.pumpAndSettle();

        expect(find.text(l10n.settingsSearchNoResultsTitle), findsOneWidget);
        expect(tester.takeException(), isNull);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    },
  );

  testWidgets('store builds exclude Check for updates from Settings search', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      final l10n = await pumpSettingsScreen(tester);

      await tester.enterText(find.byType(TextField), 'check for updates');
      await tester.pumpAndSettle();

      expect(find.text(l10n.settingsSearchNoResultsTitle), findsOneWidget);
      expect(find.text(l10n.settingsCheckForUpdatesTitle), findsNothing);
      expect(tester.takeException(), isNull);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('clear button is at least 44x44 on compact phone widths', (
    tester,
  ) async {
    await pumpSettingsScreen(tester);
    tester.view.physicalSize = const Size(390, 844);
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'proxy');
    await tester.pumpAndSettle();

    final clearFinder = find.byType(EnjoyIconButton);
    expect(clearFinder, findsOneWidget);
    final size = tester.getSize(clearFinder);
    expect(size.width, greaterThanOrEqualTo(44));
    expect(size.height, greaterThanOrEqualTo(44));
    expect(tester.takeException(), isNull);
  });
}
