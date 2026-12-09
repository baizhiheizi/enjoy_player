import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_selectable_option_card.dart';

const Key _childKey = ValueKey<String>('option-child');
final _scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF));

Widget _harness({
  required bool selected,
  VoidCallback? onTap,
  bool enabled = true,
  BorderRadius? borderRadius,
  String? semanticsLabel,
}) {
  return MaterialApp(
    theme: ThemeData(
      colorScheme: _scheme,
      useMaterial3: true,
      extensions: [EnjoyThemeTokens.build(_scheme)],
    ),
    home: Scaffold(
      body: EnjoySelectableOptionCard(
        selected: selected,
        onTap: onTap,
        enabled: enabled,
        borderRadius: borderRadius,
        semanticsLabel: semanticsLabel,
        child: const SizedBox(key: _childKey, width: 120, height: 48),
      ),
    ),
  );
}

ShapeDecoration _plate(WidgetTester tester) {
  final box = tester.widget<DecoratedBox>(
    find
        .descendant(
          of: find.byType(EnjoySelectableOptionCard),
          matching: find.byType(DecoratedBox),
        )
        .first,
  );
  return box.decoration as ShapeDecoration;
}

void main() {
  testWidgets('the selected plate fills with primaryContainer behind a 2 px '
      'primary outline', (tester) async {
    await tester.pumpWidget(_harness(selected: true));

    final plate = _plate(tester);
    final shape = plate.shape as RoundedSuperellipseBorder;
    expect(plate.color, _scheme.primaryContainer);
    expect(shape.side.color, _scheme.primary);
    expect(shape.side.width, 2);
  });

  testWidgets('the unselected plate stays transparent behind a 1 px '
      'outlineVariant outline', (tester) async {
    await tester.pumpWidget(_harness(selected: false));

    final plate = _plate(tester);
    final shape = plate.shape as RoundedSuperellipseBorder;
    expect(plate.color, Colors.transparent);
    expect(shape.side.color, _scheme.outlineVariant);
    expect(shape.side.width, 1);
  });

  testWidgets('clips and presses at radiusMd by default', (tester) async {
    await tester.pumpWidget(_harness(selected: false));

    final tokens = EnjoyThemeTokens.of(tester.element(find.byKey(_childKey)));
    final radius = BorderRadius.circular(tokens.radiusMd);
    expect(
      (_plate(tester).shape as RoundedSuperellipseBorder).borderRadius,
      radius,
    );
    expect(
      tester
          .widget<ClipRSuperellipse>(find.byType(ClipRSuperellipse))
          .borderRadius,
      radius,
    );
    expect(
      tester.widget<EnjoyPressable>(find.byType(EnjoyPressable)).borderRadius,
      radius,
    );
  });

  testWidgets('honours a border radius override on every layer', (
    tester,
  ) async {
    const radius = BorderRadius.all(Radius.circular(30));
    await tester.pumpWidget(_harness(selected: true, borderRadius: radius));

    expect(
      (_plate(tester).shape as RoundedSuperellipseBorder).borderRadius,
      radius,
    );
    expect(
      tester
          .widget<ClipRSuperellipse>(find.byType(ClipRSuperellipse))
          .borderRadius,
      radius,
    );
    expect(
      tester.widget<EnjoyPressable>(find.byType(EnjoyPressable)).borderRadius,
      radius,
    );
  });

  testWidgets('passes selection and label through to the pressable', (
    tester,
  ) async {
    await tester.pumpWidget(_harness(selected: true, semanticsLabel: 'Stripe'));

    final pressable = tester.widget<EnjoyPressable>(
      find.byType(EnjoyPressable),
    );
    expect(pressable.selected, isTrue);
    expect(pressable.semanticsLabel, 'Stripe');
  });

  testWidgets('an enabled option fires its tap handler', (tester) async {
    var taps = 0;
    await tester.pumpWidget(_harness(selected: false, onTap: () => taps++));

    await tester.tap(find.byKey(_childKey));
    await tester.pumpAndSettle();

    expect(taps, 1);
  });

  testWidgets('a disabled option drops its tap handler', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      _harness(selected: false, enabled: false, onTap: () => taps++),
    );

    await tester.tap(find.byKey(_childKey));
    await tester.pumpAndSettle();

    expect(taps, 0);
    expect(
      tester.widget<EnjoyPressable>(find.byType(EnjoyPressable)).onTap,
      isNull,
    );
  });

  testWidgets('a null handler renders the option inert', (tester) async {
    await tester.pumpWidget(_harness(selected: false));

    expect(
      tester.widget<EnjoyPressable>(find.byType(EnjoyPressable)).onTap,
      isNull,
    );
  });
}
