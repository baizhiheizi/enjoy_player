library;

import 'package:drift/native.dart';
import 'package:enjoy_player/core/analytics/analytics_capture_pref.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_switch.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/features/settings/presentation/widgets/analytics_capture_toggle_row.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _pumpRow(WidgetTester tester, ProviderContainer container) async {
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: AnalyticsCaptureToggleRow()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(executor: NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  testWidgets('renders localized label with the switch ON by default', (
    tester,
  ) async {
    final container = ProviderContainer(
      overrides: [deviceGlobalAppDatabaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);

    await _pumpRow(tester, container);

    expect(find.text('Usage analytics'), findsOneWidget);
    final switches = tester.widgetList<EnjoySwitch>(find.byType(EnjoySwitch));
    expect(switches.single.value, isTrue);
  });

  testWidgets('toggling persists the opt-out and reflects it', (tester) async {
    final container = ProviderContainer(
      overrides: [deviceGlobalAppDatabaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);

    await _pumpRow(tester, container);
    await tester.tap(find.byType(EnjoySwitch));
    await tester.pumpAndSettle();

    expect(
      tester.widgetList<EnjoySwitch>(find.byType(EnjoySwitch)).single.value,
      isFalse,
    );
    expect(await container.read(analyticsCapturePrefProvider.future), isFalse);
  });

  testWidgets('tapping the row title toggles the switch', (tester) async {
    final container = ProviderContainer(
      overrides: [deviceGlobalAppDatabaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);

    await _pumpRow(tester, container);
    await tester.tap(find.text('Usage analytics'));
    await tester.pumpAndSettle();

    expect(
      tester.widgetList<EnjoySwitch>(find.byType(EnjoySwitch)).single.value,
      isFalse,
    );
    expect(await container.read(analyticsCapturePrefProvider.future), isFalse);
  });
}
