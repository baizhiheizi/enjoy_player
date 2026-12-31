import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

import 'package:enjoy_player/core/platform/package_info_provider.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/features/settings/presentation/widgets/about_section_card.dart';
import 'package:enjoy_player/features/update/application/update_controller.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';

class _FailingUrlLauncherPlatform extends UrlLauncherPlatform {
  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async => false;

  @override
  Future<bool> canLaunch(String url) async => false;

  @override
  Future<void> closeWebView() async {}

  @override
  Future<bool> supportsMode(PreferredLaunchMode mode) async => true;

  @override
  Future<bool> supportsCloseForMode(PreferredLaunchMode mode) async => false;
}

Widget _harness({required AppDatabase db}) {
  final scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF7B61FF),
    brightness: Brightness.dark,
  );
  return ProviderScope(
    overrides: [
      deviceGlobalAppDatabaseProvider.overrideWithValue(db),
      appDatabaseProvider.overrideWithValue(db),
      updateAvailableBadgeProvider.overrideWith((ref) => false),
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
      locale: const Locale('en', 'US'),
      home: const Scaffold(
        body: SingleChildScrollView(child: AboutSectionCard()),
      ),
    ),
  );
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

  testWidgets('hides Check for updates on iOS store channel', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      await tester.pumpWidget(_harness(db: db));
      await tester.pumpAndSettle();

      final l10n = lookupAppLocalizations(const Locale('en'));
      expect(find.text(l10n.settingsCheckForUpdatesTitle), findsNothing);
      expect(find.text(l10n.settingsCheckForUpdatesSubtitle), findsNothing);
      expect(find.text(l10n.settingsResetProductTipsTitle), findsOneWidget);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('shows Check for updates on direct channel', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    try {
      await tester.pumpWidget(_harness(db: db));
      await tester.pumpAndSettle();

      final l10n = lookupAppLocalizations(const Locale('en'));
      expect(find.text(l10n.settingsCheckForUpdatesTitle), findsOneWidget);
      expect(find.text(l10n.settingsCheckForUpdatesSubtitle), findsOneWidget);
      expect(find.text(l10n.settingsAboutVersion('0.3.1')), findsOneWidget);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('reads app version from packageInfoProvider override', (
    tester,
  ) async {
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF7B61FF),
      brightness: Brightness.dark,
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          deviceGlobalAppDatabaseProvider.overrideWithValue(db),
          appDatabaseProvider.overrideWithValue(db),
          updateAvailableBadgeProvider.overrideWith((ref) => false),
          packageInfoProvider.overrideWith(
            (ref) async => PackageInfo(
              appName: 'Enjoy Player',
              packageName: 'com.enjoy.player.override',
              version: '9.8.7',
              buildNumber: '123',
            ),
          ),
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
          locale: const Locale('en', 'US'),
          home: const Scaffold(
            body: SingleChildScrollView(child: AboutSectionCard()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final l10n = lookupAppLocalizations(const Locale('en'));
    expect(find.text(l10n.settingsAboutVersion('9.8.7')), findsOneWidget);
  });

  testWidgets('shows generic error notice when launching GitHub URL fails', (
    tester,
  ) async {
    final previous = UrlLauncherPlatform.instance;
    UrlLauncherPlatform.instance = _FailingUrlLauncherPlatform();
    addTearDown(() => UrlLauncherPlatform.instance = previous);

    await tester.pumpWidget(_harness(db: db));
    await tester.pumpAndSettle();

    final l10n = lookupAppLocalizations(const Locale('en'));
    await tester.ensureVisible(find.text(l10n.settingsAboutOpenSourceTitle));
    await tester.tap(find.text(l10n.settingsAboutOpenSourceTitle));
    await tester.pumpAndSettle();

    expect(find.text(l10n.errorGenericLoadFailed), findsOneWidget);
    expect(find.text(l10n.playerOpenGenericError), findsNothing);
  });
}
