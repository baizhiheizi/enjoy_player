import 'package:enjoy_player/core/theme/app_theme.dart';
import 'package:enjoy_player/features/subscription/domain/payment_processor.dart';
import 'package:enjoy_player/features/subscription/presentation/widgets/purchase_panels.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'PrepaidPanel total row handles narrow width and large text scale without overflow',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(Brightness.light),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.6)),
            child: child!,
          ),
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: PrepaidPanel(
                months: 12,
                processor: PaymentProcessor.stripe,
                busy: false,
                unitPrice: 99.99,
                totalPrice: 1199.88,
                onMonthsChanged: (_) {},
                onProcessorChanged: (_) {},
                onContinue: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final summaryFinder = find.byKey(const ValueKey('prepaid-total-summary'));
      expect(summaryFinder, findsOneWidget);
      final labelFinder = find.descendant(
        of: summaryFinder,
        matching: find.text('Total'),
      );
      expect(labelFinder, findsOneWidget);
      expect(
        find.ancestor(of: labelFinder, matching: find.byType(Expanded)),
        findsOneWidget,
      );
    },
  );
}
