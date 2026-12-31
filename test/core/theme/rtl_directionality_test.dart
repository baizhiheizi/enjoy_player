import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:enjoy_player/core/theme/app_theme.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/widgets/anchored_popover_route.dart';
import 'package:enjoy_player/core/theme/widgets/editorial_header.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_bottom_nav.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_segmented_control.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_subpage_app_bar.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_switch.dart';
import 'package:enjoy_player/core/theme/widgets/nav_item_pill.dart';
import 'package:enjoy_player/core/theme/widgets/settings_row.dart';
import 'package:enjoy_player/features/credits/domain/credits_usage_log.dart';
import 'package:enjoy_player/features/credits/presentation/credits_usage_log_views.dart';
import 'package:enjoy_player/features/player/presentation/widgets/player_more_menu.dart';
import 'package:enjoy_player/features/transcript/presentation/subtitle_track_picker_popover_route.dart';
import 'package:enjoy_player/features/transcript/presentation/subtitle_track_picker_sections.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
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

Widget _localizedHost(Locale locale, Widget child) {
  return MaterialApp(
    locale: locale,
    supportedLocales: const [_arEG, Locale('en', 'US')],
    localizationsDelegates: const [
      AppLocalizations.delegate,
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

  testWidgets('player popovers anchor to the trailing edge', (tester) async {
    expect(
      playerMoreMenuRoute('media-1').alignment,
      AlignmentDirectional.topEnd,
      reason: 'the More menu must follow the mirrored trailing cluster',
    );
    expect(
      subtitlesPopoverRoute(child: const SizedBox.shrink()).alignment,
      AlignmentDirectional.topEnd,
      reason: 'the Subtitles popover must follow the mirrored top bar',
    );

    final resolvedRtl = playerMoreMenuRoute('media-1').alignment
        .resolve(TextDirection.rtl);
    expect(resolvedRtl, Alignment.topLeft);
    final resolvedLtr = playerMoreMenuRoute('media-1').alignment
        .resolve(TextDirection.ltr);
    expect(resolvedLtr, Alignment.topRight);
  });

  testWidgets('an expanded track section chevron rotates down in RTL', (
    tester,
  ) async {
    Widget section() => const CollapsibleTrackSection(
      title: 'Subtitles',
      isExpanded: true,
      onToggle: _noop,
      selectionLabel: 'None',
      child: SizedBox.shrink(),
    );

    await tester.pumpWidget(_localizedHost(_arEG, section()));
    final rtlRotation = tester.widget<AnimatedRotation>(
      find.descendant(
        of: find.byType(CollapsibleTrackSection),
        matching: find.byType(AnimatedRotation),
      ),
    );
    expect(
      rtlRotation.turns,
      -0.25,
      reason:
          'the mirrored glyph already points left; negating the quarter '
          'turn keeps the expanded chevron pointing down',
    );

    await tester.pumpWidget(
      _localizedHost(const Locale('en', 'US'), section()),
    );
    final ltrRotation = tester.widget<AnimatedRotation>(
      find.descendant(
        of: find.byType(CollapsibleTrackSection),
        matching: find.byType(AnimatedRotation),
      ),
    );
    expect(ltrRotation.turns, 0.25);
  });

  testWidgets('credits table numeric gutters are directional', (tester) async {
    final log = CreditsUsageLog(
      id: 'l1',
      userId: 'u1',
      date: '2024-01-15',
      timestampMs: DateTime.utc(2024, 1, 15).millisecondsSinceEpoch,
      serviceType: 'llm',
      tier: 'pro',
      creditsRequired: 10,
      usedBefore: 100,
      usedAfter: 110,
      allowed: true,
    );
    await tester.pumpWidget(
      _localizedHost(_arEG, UsageTable(logs: [log], localeName: 'ar_EG')),
    );
    await tester.pumpAndSettle();

    final physicalGutters = <EdgeInsets>[];
    var directionalGutters = 0;
    for (final element
        in find
            .descendant(
              of: find.byType(UsageTable),
              matching: find.byType(Padding),
            )
            .evaluate()) {
      final padding = (element.widget as Padding).padding;
      if (padding is EdgeInsets && padding.left == 16 && padding.right == 0) {
        physicalGutters.add(padding);
      }
      if (padding is EdgeInsetsDirectional &&
          padding.resolve(TextDirection.rtl).right == 16) {
        directionalGutters++;
      }
    }
    expect(
      physicalGutters,
      isEmpty,
      reason:
          'cellOf must not keep the physical left gutter headerCell '
          'migrated away from; headers and cells would offset in RTL',
    );
    expect(
      directionalGutters,
      greaterThanOrEqualTo(3),
      reason: 'the three numeric columns carry a directional start gutter',
    );
  });

  testWidgets('EnjoySegmentedControl thumb alignment flips in RTL', (
    tester,
  ) async {
    await tester.pumpWidget(
      _rtlHost(
        EnjoySegmentedControl<int>(
          value: 0,
          segments: const [
            EnjoySegment(value: 0, label: 'First'),
            EnjoySegment(value: 1, label: 'Second'),
          ],
          onChanged: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    final align = tester.widget<AnimatedAlign>(
      find.descendant(
        of: find.byType(EnjoySegmentedControl<int>),
        matching: find.byType(AnimatedAlign),
      ),
    );
    expect(align.alignment, AlignmentDirectional.centerStart);

    final controlCenter = tester.getCenter(
      find.byType(EnjoySegmentedControl<int>),
    );
    final thumbCenter = tester.getCenter(
      find
          .descendant(
            of: find.byType(AnimatedAlign),
            matching: find.byType(FractionallySizedBox),
          )
          .first,
    );
    expect(
      thumbCenter.dx,
      greaterThan(controlCenter.dx),
      reason: 'index 0 thumb mirrors to the right (start) side in RTL',
    );
  });

  testWidgets('EnjoyBackButton exposes a >=44x44 touch target', (tester) async {
    await tester.pumpWidget(_rtlHost(EnjoyBackButton(onPressed: () {})));
    final size = tester.getSize(find.byType(EnjoyBackButton));
    expect(size.width, greaterThanOrEqualTo(44));
    expect(size.height, greaterThanOrEqualTo(44));
  });

  testWidgets(
    'EditorialHeader zeros letterSpacing in Arabic and keeps it in English',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          locale: _arEG,
          supportedLocales: const [_arEG, Locale('en', 'US')],
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          theme: buildAppTheme(Brightness.light, _arEG),
          home: const Scaffold(
            body: Column(
              children: [
                EditorialHeader(overline: 'Library', title: 'Reading'),
                EnjoySectionHeader(title: 'Section'),
              ],
            ),
          ),
        ),
      );
      expect(tester.widget<Text>(find.text('Reading')).style?.letterSpacing, 0);
      expect(tester.widget<Text>(find.text('LIBRARY')).style?.letterSpacing, 0);
      expect(tester.widget<Text>(find.text('Section')).style?.letterSpacing, 0);

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en', 'US'),
          supportedLocales: const [_arEG, Locale('en', 'US')],
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          theme: buildAppTheme(Brightness.light, const Locale('en', 'US')),
          home: const Scaffold(
            body: Column(
              children: [
                EditorialHeader(overline: 'Library', title: 'Reading'),
                EnjoySectionHeader(title: 'Section'),
              ],
            ),
          ),
        ),
      );
      expect(
        tester.widget<Text>(find.text('Reading')).style?.letterSpacing,
        lessThan(0),
      );
      expect(
        tester.widget<Text>(find.text('LIBRARY')).style?.letterSpacing,
        greaterThan(0),
      );
      expect(
        tester.widget<Text>(find.text('Section')).style?.letterSpacing,
        lessThan(0),
      );
    },
  );

  testWidgets(
    'dialogTheme and chrome primitives zero letterSpacing in Arabic and keep it in English',
    (tester) async {
      final arTheme = buildAppTheme(Brightness.light, _arEG);
      final enTheme = buildAppTheme(Brightness.light, const Locale('en', 'US'));
      expect(arTheme.dialogTheme.titleTextStyle?.letterSpacing, 0);
      expect(enTheme.dialogTheme.titleTextStyle?.letterSpacing, lessThan(0));

      Widget buildChrome() => Scaffold(
        appBar: const EnjoySubpageAppBar(title: 'Subpage'),
        body: Column(
          children: [
            const SettingsRow(title: 'RowTitle', onTap: _noop),
            EnjoyButton.secondary(onPressed: _noop, child: const Text('Btn')),
            EnjoySegmentedControl<int>(
              value: 0,
              segments: const [
                EnjoySegment(value: 0, label: 'SegA'),
                EnjoySegment(value: 1, label: 'SegB'),
              ],
              onChanged: (_) {},
            ),
            const NavItemPill(
              icon: EnjoyIcons.home,
              label: 'NavRow',
              selected: true,
              onTap: _noop,
            ),
          ],
        ),
        bottomNavigationBar: EnjoyBottomNav(
          selectedIndex: 0,
          onDestinationSelected: (_) {},
          destinations: const [
            EnjoyBottomNavDestination(
              icon: EnjoyIcons.home,
              selectedIcon: EnjoyIcons.homeFill,
              label: 'TabHome',
            ),
          ],
        ),
      );

      await tester.pumpWidget(_localizedHost(_arEG, buildChrome()));
      expect(tester.widget<Text>(find.text('Subpage')).style?.letterSpacing, 0);
      expect(
        tester.widget<Text>(find.text('RowTitle')).style?.letterSpacing,
        0,
      );
      expect(
        tester
            .widget<FilledButton>(find.byType(FilledButton))
            .style
            ?.textStyle
            ?.resolve({})
            ?.letterSpacing,
        0,
      );
      expect(tester.widget<Text>(find.text('SegA')).style?.letterSpacing, 0);
      expect(tester.widget<Text>(find.text('NavRow')).style?.letterSpacing, 0);
      expect(tester.widget<Text>(find.text('TabHome')).style?.letterSpacing, 0);

      await tester.pumpWidget(
        _localizedHost(const Locale('en', 'US'), buildChrome()),
      );
      expect(
        tester.widget<Text>(find.text('Subpage')).style?.letterSpacing,
        lessThan(0),
      );
      expect(
        tester.widget<Text>(find.text('RowTitle')).style?.letterSpacing,
        lessThan(0),
      );
      expect(
        tester
            .widget<FilledButton>(find.byType(FilledButton))
            .style
            ?.textStyle
            ?.resolve({})
            ?.letterSpacing,
        lessThan(0),
      );
      expect(
        tester.widget<Text>(find.text('SegA')).style?.letterSpacing,
        lessThan(0),
      );
      expect(
        tester.widget<Text>(find.text('NavRow')).style?.letterSpacing,
        lessThan(0),
      );
      expect(
        tester.widget<Text>(find.text('TabHome')).style?.letterSpacing,
        greaterThan(0),
      );
    },
  );
}

void _noop() {}
