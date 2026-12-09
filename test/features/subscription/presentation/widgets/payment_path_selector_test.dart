import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_selectable_option_card.dart';
import 'package:enjoy_player/features/subscription/presentation/widgets/payment_path_selector.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';

final _scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF));

Widget _harness({
  required PaymentPath selected,
  ValueChanged<PaymentPath>? onChanged,
}) {
  return MaterialApp(
    theme: ThemeData(
      colorScheme: _scheme,
      useMaterial3: true,
      extensions: [EnjoyThemeTokens.build(_scheme)],
    ),
    locale: const Locale('en', 'US'),
    localizationsDelegates: appLocalizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      body: PaymentPathSelector(
        selected: selected,
        intervalLabel: 'USD / month',
        plan: null,
        unitPrice: null,
        onChanged: onChanged,
      ),
    ),
  );
}

ShapeDecoration _plate(WidgetTester tester, int index) {
  final box = tester.widget<DecoratedBox>(
    find
        .descendant(
          of: find.byType(EnjoySelectableOptionCard).at(index),
          matching: find.byType(DecoratedBox),
        )
        .first,
  );
  return box.decoration as ShapeDecoration;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('renders both payment paths through the shared option chrome', (
    tester,
  ) async {
    await tester.pumpWidget(_harness(selected: PaymentPath.autoRenew));
    await tester.pumpAndSettle();

    expect(find.byType(EnjoySelectableOptionCard), findsNWidgets(2));
  });

  testWidgets('the selected path takes the board treatment at radiusLg', (
    tester,
  ) async {
    await tester.pumpWidget(_harness(selected: PaymentPath.autoRenew));
    await tester.pumpAndSettle();

    final tokens = EnjoyThemeTokens.of(
      tester.element(find.byType(PaymentPathSelector)),
    );
    final selected = _plate(tester, 0);
    final selectedShape = selected.shape as RoundedSuperellipseBorder;
    expect(selected.color, _scheme.primaryContainer);
    expect(selectedShape.side.color, _scheme.primary);
    expect(selectedShape.side.width, 2);
    expect(selectedShape.borderRadius, BorderRadius.circular(tokens.radiusLg));

    final unselected = _plate(tester, 1);
    final unselectedShape = unselected.shape as RoundedSuperellipseBorder;
    expect(unselected.color, Colors.transparent);
    expect(unselectedShape.side.color, _scheme.outlineVariant);
    expect(unselectedShape.side.width, 1);
  });

  testWidgets('tapping the unselected path reports it', (tester) async {
    PaymentPath? received;
    await tester.pumpWidget(
      _harness(
        selected: PaymentPath.autoRenew,
        onChanged: (path) => received = path,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(EnjoyPressable).at(1));
    await tester.pumpAndSettle();

    expect(received, PaymentPath.prepaid);
  });

  testWidgets('a null onChanged leaves both paths inert', (tester) async {
    await tester.pumpWidget(_harness(selected: PaymentPath.prepaid));
    await tester.pumpAndSettle();

    for (final pressable in tester.widgetList<EnjoyPressable>(
      find.byType(EnjoyPressable),
    )) {
      expect(pressable.onTap, isNull);
    }
  });
}
