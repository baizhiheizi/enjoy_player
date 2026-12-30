import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/theme/app_theme.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/lookup_markdown_style.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_logo.dart';
import 'package:enjoy_player/core/theme/widgets/media_card.dart';
import 'package:enjoy_player/core/theme/widgets/skeleton.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _wrap(Widget child, {ThemeData? theme}) {
  return MaterialApp(
    theme: theme ?? buildAppTheme(Brightness.dark),
    localizationsDelegates: appLocalizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: child),
  );
}

void main() {
  testWidgets('resting MediaCardTile mounts no Opacity or implicit animators', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        SizedBox(
          width: 240,
          child: MediaCardTile(
            title: 'Resting Card',
            coverSeed: 'seed-1',
            onTap: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final tile = find.byType(MediaCardTile);
    expect(
      find.descendant(of: tile, matching: find.byType(AnimatedOpacity)),
      findsNothing,
    );
    expect(
      find.descendant(of: tile, matching: find.byType(Opacity)),
      findsNothing,
    );
    expect(
      find.descendant(of: tile, matching: find.byType(AnimatedContainer)),
      findsNothing,
    );
    expect(
      find.descendant(of: tile, matching: find.byType(AnimatedScale)),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'resting EnjoyPressable uses constant identity wrappers without implicit animators',
    (tester) async {
      await tester.pumpWidget(
        _wrap(EnjoyPressable(onTap: () {}, child: const Text('Press'))),
      );
      await tester.pumpAndSettle();

      final pressable = find.byType(EnjoyPressable);
      expect(
        find.descendant(
          of: pressable,
          matching: find.byType(AnimatedContainer),
        ),
        findsNothing,
      );
      expect(
        find.descendant(of: pressable, matching: find.byType(AnimatedScale)),
        findsNothing,
      );
      expect(
        find.descendant(of: pressable, matching: find.byType(Opacity)),
        findsNothing,
      );
      final transform = tester.widget<Transform>(
        find.descendant(of: pressable, matching: find.byType(Transform)),
      );
      expect(transform.transform, Matrix4.identity());
      final box = tester.widget<DecoratedBox>(
        find.descendant(of: pressable, matching: find.byType(DecoratedBox)),
      );
      expect(box.decoration, const BoxDecoration());
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('100-item MediaCardRow list flings with zero exceptions', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        ListView.builder(
          itemCount: 100,
          itemBuilder: (context, i) => MediaCardRow(
            title: 'Item $i',
            coverSeed: 'seed-$i',
            onTap: () {},
          ),
        ),
      ),
    );
    await tester.fling(find.byType(ListView), const Offset(0, -3000), 5000);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('Skeleton shimmer skips AnimatedBuilder and ClipRRect', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(const SkeletonSettingsList(rowCount: 8)));
    await tester.pump(const Duration(milliseconds: 16));

    final skeletons = find.byType(Skeleton);
    expect(skeletons, findsWidgets);
    expect(
      find.descendant(of: skeletons, matching: find.byType(AnimatedBuilder)),
      findsNothing,
    );
    expect(
      find.descendant(of: skeletons, matching: find.byType(ClipRRect)),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('EnjoyLogoMark fades directly in painter without Opacity layer', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(const EnjoyLogoMark(size: 64, opacity: 0.4)));
    await tester.pump();

    final mark = find.byType(EnjoyLogoMark);
    expect(
      find.descendant(of: mark, matching: find.byType(Opacity)),
      findsNothing,
    );
    expect(
      find.descendant(of: mark, matching: find.byType(CustomPaint)),
      findsOneWidget,
    );
  });

  testWidgets('buildLookupMarkdownStyleSheet memoizes per theme and tokens', (
    tester,
  ) async {
    debugResetLookupMarkdownStyleCache();
    final dark = buildAppTheme(Brightness.dark);
    final light = buildAppTheme(Brightness.light);
    late MarkdownStyleSheet first;
    late MarkdownStyleSheet second;
    late MarkdownStyleSheet third;

    await tester.pumpWidget(
      MaterialApp(
        key: const ValueKey('dark'),
        theme: dark,
        home: Builder(
          builder: (context) {
            final tokens = EnjoyThemeTokens.of(context);
            first = buildLookupMarkdownStyleSheet(context, tokens);
            second = buildLookupMarkdownStyleSheet(context, tokens);
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    expect(identical(first, second), isTrue);
    expect(debugLookupMarkdownBuildCount, 1);

    await tester.pumpWidget(
      MaterialApp(
        key: const ValueKey('light'),
        theme: light,
        home: Builder(
          builder: (context) {
            final tokens = EnjoyThemeTokens.of(context);
            third = buildLookupMarkdownStyleSheet(context, tokens);
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    expect(identical(first, third), isFalse);
    expect(debugLookupMarkdownBuildCount, 2);
  });

  testWidgets(
    'bench (local only): 100-tile MediaCardTile grid build and pump',
    tags: 'perf',
    skip: true,
    (tester) async {
      await tester.pumpWidget(
        _wrap(
          GridView.builder(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              childAspectRatio: 0.9,
            ),
            itemCount: 100,
            itemBuilder: (context, i) => MediaCardTile(
              title: 'Video $i',
              coverSeed: 'grid-$i',
              onTap: () {},
            ),
          ),
        ),
      );
      await tester.pump();

      final sw = Stopwatch()..start();
      for (var i = 0; i < 10; i++) {
        await tester.fling(find.byType(GridView), const Offset(0, -400), 2000);
        await tester.pump(const Duration(milliseconds: 16));
      }
      sw.stop();
      // ignore: avoid_print
      print('media_card_grid_fling_10_passes=${sw.elapsedMilliseconds}ms');
    },
  );

  testWidgets(
    'bench (local only): buildLookupMarkdownStyleSheet 2000 calls',
    tags: 'perf',
    skip: true,
    (tester) async {
      debugResetLookupMarkdownStyleCache();
      final theme = buildAppTheme(Brightness.dark);
      late BuildContext captured;
      late EnjoyThemeTokens tokens;
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Builder(
            builder: (context) {
              captured = context;
              tokens = EnjoyThemeTokens.of(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      buildLookupMarkdownStyleSheet(captured, tokens);
      var sink = 0;
      final sw = Stopwatch()..start();
      for (var i = 0; i < 2000; i++) {
        final s = buildLookupMarkdownStyleSheet(captured, tokens);
        sink = (sink + s.hashCode) & 0x7fffffff;
      }
      sw.stop();
      expect(debugLookupMarkdownBuildCount, 1);
      // ignore: avoid_print
      print(
        'lookup_markdown_memo_2000=${sw.elapsedMicroseconds / 1000}ms sink=$sink',
      );
    },
  );
}
