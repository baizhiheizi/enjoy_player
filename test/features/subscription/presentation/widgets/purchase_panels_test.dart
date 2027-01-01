import 'package:enjoy_player/core/theme/app_theme.dart';
import 'package:enjoy_player/features/subscription/domain/payment_processor.dart';
import 'package:enjoy_player/features/subscription/presentation/widgets/purchase_panels.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'PrepaidPanel total row keeps digits untruncated and wraps at narrow width and large text scale',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      Widget buildPanel({
        required double textScale,
        required double totalPrice,
        String currency = 'USD',
      }) {
        return MaterialApp(
          theme: buildAppTheme(Brightness.light),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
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
                totalPrice: totalPrice,
                currency: currency,
                onMonthsChanged: (_) {},
                onProcessorChanged: (_) {},
                onContinue: () {},
              ),
            ),
          ),
        );
      }

      await tester.pumpWidget(buildPanel(textScale: 1.0, totalPrice: 1199.88));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final summaryFinder = find.byKey(const ValueKey('prepaid-total-summary'));
      final normalLabelRect = tester.getRect(
        find.descendant(of: summaryFinder, matching: find.text('Total')),
      );
      final normalAmountFinder = find.descendant(
        of: summaryFinder,
        matching: find.textContaining('1,199.88'),
      );
      expect(normalAmountFinder, findsOneWidget);
      final normalAmountRect = tester.getRect(normalAmountFinder);
      expect(
        (normalAmountRect.center.dy - normalLabelRect.center.dy).abs(),
        lessThan(4),
      );
      final normalParagraph = tester.renderObject<RenderParagraph>(
        normalAmountFinder,
      );
      expect(normalParagraph.didExceedMaxLines, isFalse);

      await tester.pumpWidget(
        buildPanel(textScale: 1.6, totalPrice: 123456.89, currency: 'CHF'),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final largeLabelRect = tester.getRect(
        find.descendant(of: summaryFinder, matching: find.text('Total')),
      );
      final largeAmountFinder = find.descendant(
        of: summaryFinder,
        matching: find.textContaining('123,456.89'),
      );
      expect(largeAmountFinder, findsOneWidget);
      final largeAmountRect = tester.getRect(largeAmountFinder);
      expect(largeAmountRect.top, greaterThanOrEqualTo(largeLabelRect.bottom));
      final largeParagraph = tester.renderObject<RenderParagraph>(
        largeAmountFinder,
      );
      expect(largeParagraph.didExceedMaxLines, isFalse);
    },
  );
}
