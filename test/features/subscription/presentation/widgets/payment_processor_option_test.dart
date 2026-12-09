import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_selectable_option_card.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/features/subscription/domain/payment_processor.dart';
import 'package:enjoy_player/features/subscription/presentation/widgets/payment_processor_option.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';

Widget _harness({
  required PaymentProcessor processor,
  required bool selected,
  required bool enabled,
  VoidCallback? onSelected,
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
      body: PaymentProcessorOption(
        processor: processor,
        selected: selected,
        enabled: enabled,
        onSelected: onSelected,
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PaymentProcessor (enum helpers)', () {
    test('apiValue uses the enum name', () {
      expect(PaymentProcessor.stripe.apiValue, 'stripe');
      expect(PaymentProcessor.mixin.apiValue, 'mixin');
    });

    test('fromJson resolves known + unknown + null values', () {
      expect(PaymentProcessor.fromJson('stripe'), PaymentProcessor.stripe);
      expect(PaymentProcessor.fromJson('MIXIN'), PaymentProcessor.mixin);
      expect(PaymentProcessor.fromJson('apple'), isNull);
      expect(PaymentProcessor.fromJson(null), isNull);
    });

    test('PaymentStatus.fromJson resolves known values', () {
      expect(PaymentStatus.fromJson('pending'), PaymentStatus.pending);
      expect(PaymentStatus.fromJson('SUCCEEDED'), PaymentStatus.succeeded);
      expect(PaymentStatus.fromJson('expired'), PaymentStatus.expired);
      expect(PaymentStatus.fromJson('garbage'), isNull);
      expect(PaymentStatus.fromJson(null), isNull);
    });
  });

  group('PaymentProcessorOption', () {
    testWidgets('renders Stripe title + four brand chips when unselected', (
      tester,
    ) async {
      await tester.pumpWidget(
        _harness(
          processor: PaymentProcessor.stripe,
          selected: false,
          enabled: true,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Stripe'), findsOneWidget);
      expect(find.text('Card'), findsOneWidget);
      expect(find.text('WeChat'), findsOneWidget);
      expect(find.text('Alipay'), findsOneWidget);
      expect(find.text('Google Pay'), findsOneWidget);
      final svgCount = tester
          .widgetList<SvgPicture>(find.byType(SvgPicture))
          .length;
      expect(svgCount, 4);
      expect(find.byIcon(EnjoyIcons.radioOff), findsOneWidget);
    });

    testWidgets('renders Mixin title + six crypto chips', (tester) async {
      await tester.pumpWidget(
        _harness(
          processor: PaymentProcessor.mixin,
          selected: false,
          enabled: true,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Cryptocurrency'), findsOneWidget);
      expect(find.text('USDT'), findsOneWidget);
      expect(find.text('USDC'), findsOneWidget);
      expect(find.text('BTC'), findsOneWidget);
      expect(find.text('ETH'), findsOneWidget);
      expect(find.text('Doge'), findsOneWidget);
      expect(find.text('and more'), findsOneWidget);
      final svgCount = tester
          .widgetList<SvgPicture>(find.byType(SvgPicture))
          .length;
      expect(svgCount, 5);
    });

    testWidgets('selected=true swaps to the filled radio icon', (tester) async {
      await tester.pumpWidget(
        _harness(
          processor: PaymentProcessor.stripe,
          selected: true,
          enabled: true,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byIcon(EnjoyIcons.radioOn), findsOneWidget);
      expect(find.byIcon(EnjoyIcons.radioOff), findsNothing);
    });

    testWidgets('tapping an enabled option fires onSelected', (tester) async {
      var tapped = 0;
      await tester.pumpWidget(
        _harness(
          processor: PaymentProcessor.stripe,
          selected: false,
          enabled: true,
          onSelected: () => tapped++,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byType(EnjoyPressable).first);
      await tester.pumpAndSettle();
      expect(tapped, 1);
    });

    testWidgets('tapping a disabled option is a no-op', (tester) async {
      var tapped = 0;
      await tester.pumpWidget(
        _harness(
          processor: PaymentProcessor.mixin,
          selected: false,
          enabled: false,
          onSelected: () => tapped++,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byType(EnjoyPressable).first);
      await tester.pumpAndSettle();
      expect(tapped, 0);
    });

    testWidgets('selected renders through the shared option chrome', (
      tester,
    ) async {
      final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF));
      await tester.pumpWidget(
        _harness(
          processor: PaymentProcessor.stripe,
          selected: true,
          enabled: true,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(EnjoySelectableOptionCard), findsOneWidget);
      final plate =
          tester
                  .widget<DecoratedBox>(
                    find
                        .descendant(
                          of: find.byType(EnjoySelectableOptionCard),
                          matching: find.byType(DecoratedBox),
                        )
                        .first,
                  )
                  .decoration
              as ShapeDecoration;
      final shape = plate.shape as RoundedSuperellipseBorder;
      expect(plate.color, scheme.primaryContainer);
      expect(shape.side.color, scheme.primary);
      expect(shape.side.width, 2);
    });

    testWidgets('unselected renders through the shared option chrome', (
      tester,
    ) async {
      final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF));
      await tester.pumpWidget(
        _harness(
          processor: PaymentProcessor.stripe,
          selected: false,
          enabled: true,
        ),
      );
      await tester.pumpAndSettle();

      final plate =
          tester
                  .widget<DecoratedBox>(
                    find
                        .descendant(
                          of: find.byType(EnjoySelectableOptionCard),
                          matching: find.byType(DecoratedBox),
                        )
                        .first,
                  )
                  .decoration
              as ShapeDecoration;
      final shape = plate.shape as RoundedSuperellipseBorder;
      expect(plate.color, Colors.transparent);
      expect(shape.side.color, scheme.outlineVariant);
      expect(shape.side.width, 1);
    });
  });
}
