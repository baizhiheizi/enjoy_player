import 'package:enjoy_player/core/theme/app_theme.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/editorial_header.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_icon_tile.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_segmented_control.dart';
import 'package:enjoy_player/core/theme/widgets/settings_row.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _host(Widget child, {double width = 360, Locale? locale}) {
  return MaterialApp(
    locale: locale,
    theme: buildAppTheme(Brightness.light, locale),
    home: Scaffold(
      body: Center(
        child: SizedBox(width: width, child: child),
      ),
    ),
  );
}

void main() {
  group('SettingsRow Phase 1', () {
    testWidgets(
      'keeps full-contrast title and active icon tile when onTap is null and enabled is true',
      (tester) async {
        await tester.pumpWidget(
          _host(
            SettingsRow(
              leadingIcon: EnjoyIcons.sun,
              title: 'Theme',
              trailing: EnjoySegmentedControl<int>(
                compact: true,
                value: 0,
                segments: const [
                  EnjoySegment(value: 0, label: 'Light'),
                  EnjoySegment(value: 1, label: 'Dark'),
                ],
                onChanged: (_) {},
              ),
            ),
          ),
        );

        final title = tester.widget<Text>(find.text('Theme'));
        final cs = Theme.of(tester.element(find.text('Theme'))).colorScheme;
        expect(title.style?.color, cs.onSurface);
        final tile = tester.widget<EnjoyIconTile>(find.byType(EnjoyIconTile));
        expect(tile.enabled, isTrue);
      },
    );

    testWidgets('dims title and suppresses taps when enabled is false', (
      tester,
    ) async {
      var tapped = false;
      await tester.pumpWidget(
        _host(
          SettingsRow(
            leadingIcon: EnjoyIcons.speak,
            title: 'Native language',
            enabled: false,
            onTap: () => tapped = true,
          ),
        ),
      );

      final title = tester.widget<Text>(find.text('Native language'));
      final cs = Theme.of(tester.element(find.text('Native language')))
          .colorScheme;
      expect(title.style?.color, cs.onSurface.withValues(alpha: 0.72));
      expect(
        tester.widget<EnjoyIconTile>(find.byType(EnjoyIconTile)).enabled,
        isFalse,
      );
      expect(find.byIcon(EnjoyIcons.chevronRightDirectional), findsNothing);

      await tester.tap(find.text('Native language'));
      expect(tapped, isFalse);
    });

    testWidgets(
      'keeps disclosure chevron pinned on trailing edge in compact mode',
      (tester) async {
        await tester.pumpWidget(
          _host(
            SettingsRow(
              leadingIcon: EnjoyIcons.person,
              title: 'Account',
              valueBadge: const SettingsValuePill(label: 'user@example.com'),
              onTap: () {},
            ),
            width: 280,
          ),
        );
        await tester.pumpAndSettle();

        final rowRect = tester.getRect(find.byType(SettingsRow));
        final titleRect = tester.getRect(find.text('Account'));
        final badgeRect = tester.getRect(find.byType(SettingsValuePill));
        final chevronRect = tester.getRect(
          find.byIcon(EnjoyIcons.chevronRightDirectional),
        );

        expect(badgeRect.top, greaterThanOrEqualTo(titleRect.bottom));
        expect(chevronRect.right, greaterThan(rowRect.right - 24));
        expect(chevronRect.left, greaterThan(badgeRect.right - 1));
      },
    );

    testWidgets(
      'caps SettingsValuePill width on 328px phone cards so title is never crushed',
      (tester) async {
        await tester.pumpWidget(
          _host(
            SettingsRow(
              leadingIcon: EnjoyIcons.language,
              title: 'Display language',
              valueBadge: const SettingsValuePill(
                label: 'someone.with.a.very.long.label@example.com',
              ),
              onTap: () {},
            ),
            width: 328,
          ),
        );
        await tester.pumpAndSettle();

        final titleWidth = tester.getSize(find.text('Display language')).width;
        expect(titleWidth, greaterThanOrEqualTo(115));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'does not overflow when inline row width leaves less than 80px shared space',
      (tester) async {
        await tester.pumpWidget(
          _host(
            SettingsRow(
              leadingIcon: EnjoyIcons.language,
              title: 'Language',
              valueBadge: const SettingsValuePill(label: 'English (US)'),
              stackBelowWidth: 0,
              onTap: () {},
            ),
            width: 150,
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
      },
    );
  });

  group('EnjoySectionHeader caption overflow', () {
    testWidgets('long caption ellipsizes without crushing section title', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const EnjoySectionHeader(
            title: 'Recent lessons',
            caption: 'A very long caption that should truncate cleanly instead of crushing the heading',
          ),
          width: 320,
        ),
      );
      await tester.pumpAndSettle();

      final titleSize = tester.getSize(find.text('Recent lessons'));
      expect(titleSize.width, greaterThanOrEqualTo(120));
      final captionText = tester.widget<Text>(
        find.textContaining('A very long caption'),
      );
      expect(captionText.maxLines, 1);
      expect(captionText.overflow, TextOverflow.ellipsis);
      expect(tester.takeException(), isNull);
    });
  });

  group('enjoyIpaStyle', () {
    testWidgets('uses bundled NotoSans with UI fallbacks and zero tracking', (
      tester,
    ) async {
      late TextStyle style;
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ja', 'JP'),
          theme: buildAppTheme(Brightness.light, const Locale('ja', 'JP')),
          home: Builder(
            builder: (context) {
              style = enjoyIpaStyle(context, size: 14, color: Colors.indigo);
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      expect(style.fontFamily, kNotoSansFamily);
      expect(style.fontSize, 14);
      expect(style.fontWeight, FontWeight.w400);
      expect(style.color, Colors.indigo);
      expect(style.letterSpacing, 0);
      expect(style.fontFamilyFallback, contains(kGeistFamily));
      expect(style.fontFamilyFallback, containsAll(kArabicSansFallbacks));
      expect(
        style.fontFamilyFallback,
        containsAll(cjkSansFallbacksForLocale(const Locale('ja', 'JP'))),
      );
    });
  });
}
