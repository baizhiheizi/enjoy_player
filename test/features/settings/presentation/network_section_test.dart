import 'package:drift/native.dart';
import 'package:enjoy_player/core/network/proxy/proxy_config.dart';
import 'package:enjoy_player/core/network/proxy/proxy_http_overrides.dart';
import 'package:enjoy_player/core/network/proxy/proxy_probe.dart';
import 'package:enjoy_player/core/network/proxy/proxy_providers.dart';
import 'package:enjoy_player/core/network/proxy/resolved_proxy.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/data/db/settings_keys.dart';
import 'package:enjoy_player/features/settings/presentation/widgets/sections/network_section.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _InMemoryProxyCredentialStore implements ProxyCredentialStoreBase {
  StoredProxyCredentials? value;

  @override
  Future<void> deleteCredentials() async {
    value = null;
  }

  @override
  Future<StoredProxyCredentials?> readCredentials() async => value;

  @override
  Future<void> writeCredentials(StoredProxyCredentials credentials) async {
    value = credentials;
  }
}

void main() {
  late AppDatabase db;
  late SystemProxyCoordinator coordinator;

  setUp(() {
    db = AppDatabase(executor: NativeDatabase.memory());
    coordinator = SystemProxyCoordinator(
      reader: () async => const ResolvedProxy(
        http: ProxyEndpoint('127.0.0.1', 7890),
        source: 'scutil',
      ),
    );
  });

  tearDown(() async {
    await db.close();
  });

  Future<ProviderContainer> pump(WidgetTester tester) async {
    final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF));
    final container = ProviderContainer(
      overrides: [
        deviceGlobalAppDatabaseProvider.overrideWithValue(db),
        proxyCredentialStoreProvider.overrideWithValue(
          _InMemoryProxyCredentialStore(),
        ),
        systemProxyCoordinatorProvider.overrideWithValue(coordinator),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: ThemeData(
            colorScheme: scheme,
            extensions: [EnjoyThemeTokens.build(scheme)],
          ),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          home: const Scaffold(
            body: SingleChildScrollView(child: NetworkSectionBody()),
          ),
        ),
      ),
    );
    await tester.runAsync(
      () => container.read(networkProxySettingsProvider.future),
    );
    await tester.pumpAndSettle();
    return container;
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('shows the resolved system proxy as the effective proxy', (
    tester,
  ) async {
    await pump(tester);
    expect(find.text('127.0.0.1:7890 (scutil)'), findsOneWidget);
    expect(find.text('Proxy address'), findsNothing);
  });

  testWidgets('manual mode validates then persists the address', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.text('Manual'));
    await tester.pumpAndSettle();
    expect(find.text('Proxy address'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'socks5://h:1');
    await tester.tap(find.text('Save proxy'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('SOCKS proxies are not supported'),
      findsNWidgets(2),
    );

    await tester.enterText(find.byType(TextField), '10.1.1.1:3128');
    await tester.tap(find.text('Save proxy'));
    await settle(tester);

    final mode = await tester.runAsync(
      () => db.settingsDao.readSetting(SettingsKeys.networkProxyMode),
    );
    final url = await tester.runAsync(
      () => db.settingsDao.readSetting(SettingsKeys.networkProxyUrl),
    );
    expect(mode, 'manual');
    expect(url, '10.1.1.1:3128');
    expect(coordinator.config.mode, ProxyMode.manual);
    expect(find.text('10.1.1.1:3128 (manual)'), findsOneWidget);
  });

  testWidgets('direct mode persists and shows direct', (tester) async {
    await pump(tester);
    await tester.tap(find.text('Direct'));
    await settle(tester);
    expect(find.text('Direct (no proxy)'), findsWidgets);
    final mode = await tester.runAsync(
      () => db.settingsDao.readSetting(SettingsKeys.networkProxyMode),
    );
    expect(mode, 'direct');
  });

  testWidgets(
    'switching between manual, direct, and manual preserves settings',
    (tester) async {
      await pump(tester);
      await tester.tap(find.text('Manual'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), '10.1.1.1:3128');
      await tester.tap(find.text('Save proxy'));
      await settle(tester);
      expect(coordinator.config.mode, ProxyMode.manual);

      await tester.tap(find.text('Direct'));
      await settle(tester);
      final directMode = await tester.runAsync(
        () => db.settingsDao.readSetting(SettingsKeys.networkProxyMode),
      );
      expect(directMode, 'direct');
      expect(coordinator.config.mode, ProxyMode.direct);

      await tester.tap(find.text('Manual'));
      await settle(tester);
      final manualMode = await tester.runAsync(
        () => db.settingsDao.readSetting(SettingsKeys.networkProxyMode),
      );
      expect(manualMode, 'manual');
      expect(coordinator.config.mode, ProxyMode.manual);
      expect(find.text('10.1.1.1:3128 (manual)'), findsOneWidget);
    },
  );

  testWidgets('persisted https manual proxy surfaces error instead of direct', (
    tester,
  ) async {
    await db.settingsDao.setValue(SettingsKeys.networkProxyMode.name, 'manual');
    await db.settingsDao.setValue(
      SettingsKeys.networkProxyUrl.name,
      'https://proxy.example:8443',
    );
    await pump(tester);

    expect(find.text('Direct (no proxy)'), findsNothing);
    expect(
      find.textContaining('SOCKS proxies are not supported'),
      findsOneWidget,
    );
    expect(coordinator.current.blocked, isTrue);
  });

  testWidgets('uses Duet EnjoyButton controls with no raw Material buttons', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.text('Manual'));
    await tester.pumpAndSettle();

    final enjoyButtons = find.byType(EnjoyButton);
    expect(enjoyButtons, findsAtLeastNWidgets(2));
    expect(
      find.byType(FilledButton).evaluate().length,
      find
          .descendant(of: enjoyButtons, matching: find.byType(FilledButton))
          .evaluate()
          .length,
    );
    expect(
      find.byType(OutlinedButton).evaluate().length,
      find
          .descendant(of: enjoyButtons, matching: find.byType(OutlinedButton))
          .evaluate()
          .length,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'long proxy route truncates with ellipsis without overflowing at 360px',
    (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF));
      const longRoute = 'http://proxy.corporate.local:8080';
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            colorScheme: scheme,
            extensions: [EnjoyThemeTokens.build(scheme)],
          ),
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 34),
              child: Builder(
                builder: (context) => NetworkProbeResultRow(
                  result: const ProxyProbeResult(
                    label: 'Enjoy API',
                    route: longRoute,
                    reachable: true,
                    elapsed: Duration(milliseconds: 142),
                  ),
                  route: longRoute,
                  semanticsLabel: 'Enjoy API ok',
                  tokens: EnjoyThemeTokens.of(context),
                  textTheme: Theme.of(context).textTheme,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final labelSize = tester.getSize(find.text('Enjoy API'));
      expect(labelSize.width, greaterThan(50));
      final routeText = tester.widget<Text>(find.text(longRoute));
      expect(routeText.maxLines, 1);
      expect(routeText.overflow, TextOverflow.ellipsis);
    },
  );
}
