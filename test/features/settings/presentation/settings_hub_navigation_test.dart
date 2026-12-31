/// Phone hub drill-in: tapping a hub section row pushes the section page and
/// renders that section's body under the subpage chrome.
library;

import 'package:drift/native.dart';
import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/core/network/proxy/proxy_http_overrides.dart';
import 'package:enjoy_player/core/network/proxy/proxy_providers.dart';
import 'package:enjoy_player/core/network/proxy/resolved_proxy.dart';
import 'package:enjoy_player/core/routing/route_paths.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/settings/domain/settings_search_entry.dart';
import 'package:enjoy_player/features/settings/presentation/settings_screen.dart';
import 'package:enjoy_player/features/settings/presentation/settings_section_page.dart';
import 'package:enjoy_player/features/settings/presentation/widgets/sections/appearance_device_section.dart';
import 'package:enjoy_player/features/settings/presentation/widgets/sections/learning_language_section.dart';
import 'package:enjoy_player/features/settings/presentation/widgets/sections/sync_services_section.dart';
import 'package:enjoy_player/features/shadow_reading/application/recording_input_device_controller.dart';
import 'package:enjoy_player/features/sync/application/sync_providers.dart';
import 'package:enjoy_player/features/sync/domain/sync_queue_snapshot.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../../fakes/fakes.dart';

const _fakeProfile = UserProfile(
  id: 'user-1',
  email: 'reader@example.com',
  name: 'Reader',
  goal: 30,
);

class _SignedInAuthCtrl extends AuthCtrl {
  @override
  Future<AuthState> build() async => const AuthSignedIn(profile: _fakeProfile);
}

class _StaticPrefsCtrl extends AppPreferencesCtrl {
  @override
  Future<AppPreferencesState> build() async => AppPreferencesState.initial;
}

GoRouter _router() => GoRouter(
  initialLocation: AppRoutes.settings,
  routes: [
    GoRoute(
      path: AppRoutes.settings,
      builder: (_, _) => const SettingsScreen(),
    ),
    GoRoute(
      path: AppRoutes.settingsLearningLanguage,
      builder: (_, _) => const SettingsSectionPageScreen(
        sectionId: SettingsSectionIds.learningLanguage,
      ),
    ),
    GoRoute(
      path: AppRoutes.settingsAppearanceDevice,
      builder: (_, _) => const SettingsSectionPageScreen(
        sectionId: SettingsSectionIds.appearanceDevice,
      ),
    ),
    GoRoute(
      path: AppRoutes.settingsSyncServices,
      builder: (_, _) => const SettingsSectionPageScreen(
        sectionId: SettingsSectionIds.syncServices,
      ),
    ),
  ],
);

Future<AppLocalizations> _pumpHub(WidgetTester tester, AppDatabase db) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF7B61FF),
    brightness: Brightness.dark,
  );
  final coordinator = SystemProxyCoordinator(
    reader: () async => const ResolvedProxy(
      http: ProxyEndpoint('127.0.0.1', 7890),
      source: 'scutil',
    ),
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        deviceGlobalAppDatabaseProvider.overrideWithValue(db),
        appDatabaseProvider.overrideWithValue(db),
        systemProxyCoordinatorProvider.overrideWithValue(coordinator),
        authCtrlProvider.overrideWith(_SignedInAuthCtrl.new),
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
      child: MaterialApp.router(
        theme: ThemeData(
          colorScheme: scheme,
          useMaterial3: true,
          brightness: Brightness.dark,
          extensions: [EnjoyThemeTokens.build(scheme)],
        ),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: _router(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return AppLocalizations.delegate.load(const Locale('en'));
}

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

  testWidgets('hub omits the circular AccountCard loop to /profile', (
    tester,
  ) async {
    final l10n = await _pumpHub(tester, db);

    expect(find.text(_fakeProfile.name), findsNothing);
    expect(find.textContaining(_fakeProfile.email), findsNothing);
    expect(find.text(l10n.settingsSectionAccountSecurity), findsOneWidget);
  });

  testWidgets(
    'tapping Learning & Language pushes the section page with goal and language rows',
    (tester) async {
      final l10n = await _pumpHub(tester, db);

      expect(find.text(l10n.settingsSectionLearningLanguage), findsOneWidget);
      expect(find.text(l10n.settingsAppearanceDisplayLanguage), findsNothing);

      await tester.tap(find.text(l10n.settingsSectionLearningLanguage));
      await tester.pumpAndSettle();

      expect(find.byType(SettingsSectionPageScreen), findsOneWidget);
      expect(find.byType(LearningLanguageSectionBody), findsOneWidget);
      expect(find.text(l10n.profileSectionGoal), findsOneWidget);
      expect(find.text(l10n.settingsAppearanceDisplayLanguage), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'tapping Appearance & Device shows theme and opens mic picker directly',
    (tester) async {
      final l10n = await _pumpHub(tester, db);

      await tester.tap(find.text(l10n.settingsSectionAppearanceDevice));
      await tester.pumpAndSettle();

      expect(find.byType(AppearanceDeviceSectionBody), findsOneWidget);
      expect(find.text(l10n.settingsAppearanceTheme), findsOneWidget);
      expect(find.text(l10n.settingsRecordingMicTitle), findsOneWidget);
      await tester.tap(find.text(l10n.settingsRecordingMicTitle));
      await tester.pumpAndSettle();
      expect(find.text(l10n.settingsRecordingMicDialogTitle), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('tapping Sync & Services shows sync, AI, and proxy rows', (
    tester,
  ) async {
    final l10n = await _pumpHub(tester, db);

    expect(find.text(l10n.settingsSectionSyncServices), findsOneWidget);

    await tester.tap(find.text(l10n.settingsSectionSyncServices));
    await tester.pumpAndSettle();

    expect(find.byType(SettingsSectionPageScreen), findsOneWidget);
    expect(find.byType(SyncServicesSectionBody), findsOneWidget);
    expect(find.text(l10n.syncSettingsTileTitle), findsOneWidget);
    expect(find.text(l10n.settingsAiProvidersTileTitle), findsOneWidget);
    expect(find.text(l10n.settingsNetworkProxyModeTitle), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
