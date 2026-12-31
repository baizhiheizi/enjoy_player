import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_selectable_option_card.dart';
import 'package:enjoy_player/features/subscription/presentation/widgets/subscription_duration_selector.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _harness({
  required int months,
  required ValueChanged<int> onMonthsChanged,
  required bool enabled,
  int minMonths = kSubscriptionMinCustomMonths,
}) {
  final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF));
  return MaterialApp(
    theme: ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      extensions: [EnjoyThemeTokens.build(scheme)],
    ),
    locale: const Locale('en', 'US'),
    localizationsDelegates: appLocalizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      body: SingleChildScrollView(
        child: SubscriptionDurationSelector(
          months: months,
          minMonths: minMonths,
          enabled: enabled,
          onMonthsChanged: onMonthsChanged,
        ),
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SubscriptionDurationSelector — preset mapping', () {
    testWidgets('renders the four preset chips', (tester) async {
      await tester.pumpWidget(
        _harness(months: 1, onMonthsChanged: (_) {}, enabled: true),
      );
      await tester.pumpAndSettle();
      expect(find.byType(SubscriptionDurationSelector), findsOneWidget);
      expect(find.text('1 month'), findsOneWidget);
      expect(find.text('1 season'), findsOneWidget);
      expect(find.text('1 year'), findsOneWidget);
      expect(find.text('Custom'), findsOneWidget);
    });

    testWidgets('renders the duration label and chip rows', (tester) async {
      await tester.pumpWidget(
        _harness(months: 3, onMonthsChanged: (_) {}, enabled: true),
      );
      await tester.pumpAndSettle();
      expect(find.text('Duration'), findsOneWidget);
      expect(find.text('1 season'), findsOneWidget);
    });

    testWidgets('every preset chip renders through the shared option chrome', (
      tester,
    ) async {
      final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF));
      await tester.pumpWidget(
        _harness(months: 1, onMonthsChanged: (_) {}, enabled: true),
      );
      await tester.pumpAndSettle();

      expect(find.byType(EnjoySelectableOptionCard), findsNWidgets(4));

      ShapeDecoration plateAt(int index) =>
          tester
                  .widget<DecoratedBox>(
                    find
                        .descendant(
                          of: find.byType(EnjoySelectableOptionCard).at(index),
                          matching: find.byType(DecoratedBox),
                        )
                        .first,
                  )
                  .decoration
              as ShapeDecoration;

      final selected = plateAt(0);
      final selectedShape = selected.shape as RoundedSuperellipseBorder;
      expect(selected.color, scheme.primaryContainer);
      expect(selectedShape.side.color, scheme.primary);
      expect(selectedShape.side.width, 2);

      for (var i = 1; i < 4; i++) {
        final plate = plateAt(i);
        final shape = plate.shape as RoundedSuperellipseBorder;
        expect(plate.color, Colors.transparent, reason: 'chip $i');
        expect(shape.side.color, scheme.outlineVariant, reason: 'chip $i');
        expect(shape.side.width, 1, reason: 'chip $i');
      }
    });
  });

  group('SubscriptionDurationSelector — interactions', () {
    testWidgets(
      'tapping a non-custom preset emits onMonthsChanged with that preset value',
      (tester) async {
        var received = 0;
        await tester.pumpWidget(
          _harness(
            months: 1,
            onMonthsChanged: (m) => received = m,
            enabled: true,
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('1 year'));
        await tester.pumpAndSettle();
        expect(received, 12);
      },
    );

    testWidgets('tapping custom preset reveals the TextField', (tester) async {
      await tester.pumpWidget(
        _harness(months: 1, onMonthsChanged: (_) {}, enabled: true),
      );
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsNothing);

      await tester.tap(find.text('Custom'));
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsOneWidget);
    });

    testWidgets(
      'custom field validates range inline and stepper adjusts cleanly',
      (tester) async {
        var received = 0;
        bool? latestValid;
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(
              colorScheme: ColorScheme.fromSeed(
                seedColor: const Color(0xFF7B61FF),
              ),
              useMaterial3: true,
              extensions: [
                EnjoyThemeTokens.build(
                  ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF)),
                ),
              ],
            ),
            locale: const Locale('en', 'US'),
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: SingleChildScrollView(
                child: SubscriptionDurationSelector(
                  months: 5,
                  enabled: true,
                  onMonthsChanged: (m) => received = m,
                  onValidityChanged: (v) => latestValid = v,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Custom'));
        await tester.pumpAndSettle();
        received = 0;

        await tester.enterText(find.byType(TextField), '99');
        await tester.pumpAndSettle();
        expect(received, 0);
        expect(latestValid, isFalse);
        expect(
          find.byKey(const ValueKey('custom-months-error')),
          findsOneWidget,
        );

        await tester.enterText(find.byType(TextField), '0');
        await tester.pumpAndSettle();
        expect(received, 0);
        expect(latestValid, isFalse);

        await tester.enterText(find.byType(TextField), '6');
        await tester.pumpAndSettle();
        expect(received, 6);
        expect(latestValid, isTrue);
        expect(find.byKey(const ValueKey('custom-months-error')), findsNothing);

        final decBtn = tester.widget<EnjoyIconButton>(
          find.byKey(const ValueKey('custom-months-decrement')),
        );
        final incBtn = tester.widget<EnjoyIconButton>(
          find.byKey(const ValueKey('custom-months-increment')),
        );
        expect(decBtn.tooltip, 'Decrease months');
        expect(incBtn.tooltip, 'Increase months');
        expect(decBtn.tooltip, isNot(incBtn.tooltip));

        await tester.tap(find.byKey(const ValueKey('custom-months-increment')));
        await tester.pumpAndSettle();
        expect(received, 7);

        await tester.tap(find.byKey(const ValueKey('custom-months-decrement')));
        await tester.pumpAndSettle();
        expect(received, 6);
      },
    );

    testWidgets('minMonths 3 hides 1 month preset and flags <3 as invalid', (
      tester,
    ) async {
      var received = 3;
      await tester.pumpWidget(
        _harness(
          months: 3,
          minMonths: 3,
          onMonthsChanged: (m) => received = m,
          enabled: true,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('1 month'), findsNothing);
      expect(find.text('1 season'), findsOneWidget);
      expect(find.text('1 year'), findsOneWidget);
      expect(find.text('Custom'), findsOneWidget);

      await tester.tap(find.text('Custom'));
      await tester.pumpAndSettle();
      expect(find.text('Enter between 3 and 12 months'), findsOneWidget);

      received = 0;
      await tester.enterText(find.byType(TextField), '1');
      await tester.pumpAndSettle();
      expect(received, 0);
      expect(find.byKey(const ValueKey('custom-months-error')), findsOneWidget);
    });

    testWidgets(
      'didUpdateWidget re-syncs preset to a non-custom value when widget.months changes',
      (tester) async {
        var received = 1;
        await tester.pumpWidget(
          _harness(
            months: 1,
            onMonthsChanged: (m) => received = m,
            enabled: true,
          ),
        );
        await tester.pumpAndSettle();

        await tester.pumpWidget(
          _harness(
            months: 3,
            onMonthsChanged: (m) => received = m,
            enabled: true,
          ),
        );
        await tester.pumpAndSettle();
        expect(received, 1);
      },
    );
  });

  group('SubscriptionDurationSelector — disabled state', () {
    testWidgets('does not fire onMonthsChanged when disabled', (tester) async {
      var received = 0;
      await tester.pumpWidget(
        _harness(
          months: 1,
          onMonthsChanged: (m) => received = m,
          enabled: false,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('1 year'));
      await tester.pumpAndSettle();
      expect(received, 0);
    });
  });
}
