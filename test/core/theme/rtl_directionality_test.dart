import 'package:enjoy_player/core/theme/app_theme.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/widgets/anchored_popover_route.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_subpage_app_bar.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_switch.dart';
import 'package:enjoy_player/features/settings/presentation/widgets/settings_row.dart';
import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalCupertinoLocalizations, GlobalMaterialLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _arEG = Locale('ar', 'EG');
const _contentKey = ValueKey<String>('rtl-popover-content');

Widget _rtlHost(Widget child) {
  return MaterialApp(
    locale: _arEG,
    supportedLocales: const [_arEG, Locale('en', 'US')],
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    theme: buildAppTheme(Brightness.light),
    home: Scaffold(body: Center(child: child)),
  );
}

void main() {
  testWidgets('ar-EG resolves to RTL directionality', (tester) async {
    TextDirection? seen;
    await tester.pumpWidget(
      _rtlHost(
        Builder(
          builder: (context) {
            seen = Directionality.of(context);
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    expect(seen, TextDirection.rtl);
  });

  testWidgets('an on switch thumb sits at the trailing (left) edge', (
    tester,
  ) async {
    await tester.pumpWidget(
      _rtlHost(const EnjoySwitch(value: true, onChanged: null)),
    );
    await tester.pumpAndSettle();

    final align = tester.widget<AnimatedAlign>(
      find.descendant(
        of: find.byType(EnjoySwitch),
        matching: find.byType(AnimatedAlign),
      ),
    );
    expect(align.alignment, AlignmentDirectional.centerEnd);

    final switchCenter = tester.getCenter(find.byType(EnjoySwitch));
    final thumbCenter = tester.getCenter(
      find
          .descendant(
            of: find.byType(AnimatedAlign),
            matching: find.byType(AnimatedContainer),
          )
          .first,
    );
    expect(
      thumbCenter.dx,
      lessThan(switchCenter.dx),
      reason: 'in RTL the on thumb mirrors to the left (end) edge',
    );
  });

  testWidgets('the back button glyph mirrors in RTL', (tester) async {
    await tester.pumpWidget(_rtlHost(EnjoyBackButton(onPressed: () {})));

    final icon = tester.widget<Icon>(
      find.descendant(
        of: find.byType(EnjoyBackButton),
        matching: find.byType(Icon),
      ),
    );
    expect(icon.icon?.codePoint, EnjoyIcons.back.codePoint);
    expect(
      icon.icon?.matchTextDirection,
      isTrue,
      reason: 'the back chevron must point right under RTL',
    );
  });

  testWidgets('a settings disclosure chevron mirrors in RTL', (tester) async {
    await tester.pumpWidget(
      _rtlHost(SettingsRow(title: 'Language', onTap: () {})),
    );

    final icon = tester.widget<Icon>(
      find
          .descendant(of: find.byType(SettingsRow), matching: find.byType(Icon))
          .first,
    );
    expect(icon.icon?.codePoint, EnjoyIcons.chevronRight.codePoint);
    expect(icon.icon?.matchTextDirection, isTrue);
  });

  testWidgets('an end-anchored popover docks left in RTL', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: _arEG,
        supportedLocales: const [_arEG, Locale('en', 'US')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        theme: buildAppTheme(Brightness.light),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(
              AnchoredPopoverRoute<void>(
                barrierLabel: 'Margin',
                alignment: AlignmentDirectional.centerEnd,
                slideOffset: const Offset(1, 0),
                builder: (context) =>
                    const SizedBox(key: _contentKey, width: 200, height: 100),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    final size = tester.view.physicalSize / tester.view.devicePixelRatio;
    final center = tester.getCenter(find.byKey(_contentKey));
    expect(
      center.dx,
      lessThan(size.width / 2),
      reason: 'centerEnd is the left edge under RTL directionality',
    );
  });
}
