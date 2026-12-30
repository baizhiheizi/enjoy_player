import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/theme/app_theme.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';

Widget _host({
  required Brightness brightness,
  required Widget child,
  bool disableAnimations = false,
  Size size = const Size(1024, 768),
}) {
  return MediaQuery(
    data: MediaQueryData(size: size, disableAnimations: disableAnimations),
    child: MaterialApp(
      theme: buildAppTheme(brightness),
      home: Scaffold(body: Center(child: child)),
    ),
  );
}

EnjoyThemeTokens _tokens(Brightness brightness) => EnjoyThemeTokens.build(
  ColorScheme.fromSeed(seedColor: Colors.blue, brightness: brightness),
);

void main() {
  testWidgets('EnjoyIconButton brand uses gradient fill and white glyph', (
    tester,
  ) async {
    for (final brightness in [Brightness.light, Brightness.dark]) {
      await tester.pumpWidget(
        _host(
          brightness: brightness,
          child: EnjoyIconButton(
            icon: EnjoyIcons.play,
            tooltip: 'Play',
            variant: EnjoyButtonVariant.brand,
            onPressed: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      final button = tester.widget<IconButton>(find.byType(IconButton));
      expect(button.style?.foregroundColor?.resolve({}), Colors.white);
      expect(button.style?.backgroundBuilder, isNotNull);
    }
  });

  testWidgets('EnjoyIconButton secondary and tonal resolve paper + hairline', (
    tester,
  ) async {
    final t = _tokens(Brightness.light);
    for (final variant in [
      EnjoyButtonVariant.secondary,
      EnjoyButtonVariant.tonal,
    ]) {
      await tester.pumpWidget(
        _host(
          brightness: Brightness.light,
          child: EnjoyIconButton(
            icon: EnjoyIcons.settings,
            tooltip: 'Settings',
            variant: variant,
            onPressed: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      final button = tester.widget<IconButton>(find.byType(IconButton));
      expect(button.style?.backgroundColor?.resolve({}), t.paper);
      expect(button.style?.side?.resolve({})?.color, t.line);
    }
  });

  testWidgets('EnjoyIconButton defaults to desktop and phone edge sizes', (
    tester,
  ) async {
    final t = _tokens(Brightness.light);

    await tester.pumpWidget(
      _host(
        brightness: Brightness.light,
        size: const Size(1024, 768),
        child: EnjoyIconButton(
          icon: EnjoyIcons.settings,
          tooltip: 'Settings',
          onPressed: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    final desktopButton = tester.widget<IconButton>(find.byType(IconButton));
    expect(
      desktopButton.style?.fixedSize?.resolve({}),
      Size(t.iconButtonSize, t.iconButtonSize),
    );

    await tester.pumpWidget(
      _host(
        brightness: Brightness.light,
        size: const Size(390, 844),
        child: EnjoyIconButton(
          icon: EnjoyIcons.settings,
          tooltip: 'Settings',
          onPressed: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    final phoneButton = tester.widget<IconButton>(find.byType(IconButton));
    expect(
      phoneButton.style?.fixedSize?.resolve({}),
      Size(t.iconButtonSizePhone, t.iconButtonSizePhone),
    );
  });

  testWidgets('shared press feedback scales EnjoyButton and EnjoyIconButton', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        brightness: Brightness.light,
        child: EnjoyButton.primary(onPressed: () {}, child: const Text('Go')),
      ),
    );
    await tester.pumpAndSettle();
    final buttonGesture = await tester.startGesture(
      tester.getCenter(find.byType(EnjoyButton)),
    );
    await tester.pump();
    expect(
      tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale,
      0.97,
    );
    await buttonGesture.up();
    await tester.pumpAndSettle();
    expect(tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale, 1.0);

    await tester.pumpWidget(
      _host(
        brightness: Brightness.light,
        child: EnjoyIconButton(
          icon: EnjoyIcons.play,
          tooltip: 'Play',
          onPressed: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    final iconGesture = await tester.startGesture(
      tester.getCenter(find.byType(EnjoyIconButton)),
    );
    await tester.pump(const Duration(milliseconds: 120));
    expect(
      tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale,
      0.94,
    );
    await iconGesture.up();
    await tester.pumpAndSettle();
    expect(tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale, 1.0);
  });

  testWidgets('press feedback honours disableAnimations', (tester) async {
    await tester.pumpWidget(
      _host(
        brightness: Brightness.light,
        disableAnimations: true,
        child: EnjoyIconButton(
          icon: EnjoyIcons.play,
          tooltip: 'Play',
          onPressed: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(EnjoyIconButton)),
    );
    await tester.pump(const Duration(milliseconds: 120));
    expect(tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale, 1.0);
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('disabled styling differs from enabled styling', (tester) async {
    for (final variant in [
      EnjoyButtonVariant.brand,
      EnjoyButtonVariant.primary,
      EnjoyButtonVariant.destructive,
      EnjoyButtonVariant.secondary,
    ]) {
      await tester.pumpWidget(
        _host(
          brightness: Brightness.dark,
          child: EnjoyIconButton(
            icon: EnjoyIcons.delete,
            tooltip: 'Action',
            variant: variant,
            onPressed: () {},
          ),
        ),
      );
      final enabledBtn = tester.widget<IconButton>(find.byType(IconButton));
      final enabledBg = enabledBtn.style?.backgroundColor?.resolve({});
      final enabledFg = enabledBtn.style?.foregroundColor?.resolve({});

      await tester.pumpWidget(
        _host(
          brightness: Brightness.dark,
          child: EnjoyIconButton(
            icon: EnjoyIcons.delete,
            tooltip: 'Action',
            variant: variant,
            onPressed: null,
          ),
        ),
      );
      final disabledBtn = tester.widget<IconButton>(find.byType(IconButton));
      final disabledBg = disabledBtn.style?.backgroundColor?.resolve({
        WidgetState.disabled,
      });
      final disabledFg = disabledBtn.style?.foregroundColor?.resolve({
        WidgetState.disabled,
      });
      expect(disabledFg, isNot(equals(enabledFg)));
      if (variant == EnjoyButtonVariant.brand) {
        expect(disabledBtn.style?.backgroundBuilder, isNull);
      } else {
        expect(disabledBg, isNot(equals(enabledBg)));
      }
    }
  });
}
