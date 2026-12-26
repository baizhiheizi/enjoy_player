import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:drift/native.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/features/settings/application/api_endpoint_settings_provider.dart';
import 'package:enjoy_player/features/settings/presentation/widgets/sections/developer_section.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalCupertinoLocalizations, GlobalMaterialLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Widget buildHost(ProviderContainer container) {
  return UncontrolledProviderScope(
    container: container,
    child: const MaterialApp(
      localizationsDelegates: [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: DeveloperSectionBody()),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late ProviderContainer container;

  setUp(() {
    db = AppDatabase(executor: NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [deviceGlobalAppDatabaseProvider.overrideWithValue(db)],
    );
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  testWidgets('renders API URL and AI API URL disclosure rows', (tester) async {
    await tester.pumpWidget(buildHost(container));
    await tester.pumpAndSettle();

    expect(find.byIcon(EnjoyIcons.server), findsOneWidget);
    expect(find.byIcon(EnjoyIcons.robot), findsOneWidget);
    expect(find.byIcon(EnjoyIcons.chevronDown), findsNWidgets(2));
  });

  testWidgets('expanding the API URL tile reveals the editor', (tester) async {
    await tester.pumpWidget(buildHost(container));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(EnjoyIcons.server));
    await tester.pumpAndSettle();

    expect(find.byType(TextField), findsAtLeast(1));
    expect(find.byType(EnjoyButton), findsOneWidget);
  });

  testWidgets(
    'AI API URL tile contains Save and Use API URL buttons after expand',
    (tester) async {
      await tester.pumpWidget(buildHost(container));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(EnjoyIcons.robot));
      await tester.pumpAndSettle();

      expect(find.byType(TextField), findsAtLeast(1));
      expect(find.byType(EnjoyButton), findsNWidgets(2));
    },
  );

  test(
    'apiBaseUrlProvider builds from default when no persisted value',
    () async {
      final url = await container.read(apiBaseUrlProvider.future);
      expect(url, startsWith('https://'));
    },
  );

  test('setBaseUrl persists and updates state', () async {
    final notifier = container.read(apiBaseUrlProvider.notifier);
    await notifier.setBaseUrl('https://example.test/api');
    expect(
      await container.read(apiBaseUrlProvider.future),
      'https://example.test/api',
    );
  });
}
