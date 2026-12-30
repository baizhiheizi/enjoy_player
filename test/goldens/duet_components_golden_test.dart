import 'dart:convert';
import 'dart:io';

import 'package:enjoy_player/core/theme/app_theme.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_pill_badge.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_switch.dart';
import 'package:enjoy_player/features/library/presentation/library_screen.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:enjoy_player/shell/root_shell.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../duet_gallery/fixtures.dart';

Future<void> _loadBundledManifestFonts() async {
  final raw = await rootBundle.loadString('FontManifest.json');
  final list = json.decode(raw) as List<dynamic>;
  for (final entry in list) {
    final map = entry as Map<String, dynamic>;
    final family = map['family'] as String;
    final loader = FontLoader(family);
    for (final font in map['fonts'] as List<dynamic>) {
      final asset = (font as Map<String, dynamic>)['asset'] as String;
      loader.addFont(rootBundle.load(asset));
    }
    await loader.load();
  }
}

Widget _duetPrimitivesBoard(Brightness brightness) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: buildAppTheme(Brightness.light),
    darkTheme: buildAppTheme(Brightness.dark),
    themeMode: brightness == Brightness.dark ? ThemeMode.dark : ThemeMode.light,
    locale: const Locale('en', 'US'),
    localizationsDelegates: appLocalizationsDelegates,
    supportedLocales: const [Locale('en', 'US')],
    home: Scaffold(
      body: Builder(
        builder: (context) {
          final t = EnjoyThemeTokens.of(context);
          return Container(
            color: t.ground,
            padding: const EdgeInsets.all(24),
            child: Center(
              child: SizedBox(
                width: 680,
                child: EnjoyCard(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'Duet Components',
                            style: enjoyDisplayStyle(
                              context,
                              size: 26,
                              color: t.ink,
                            ),
                          ),
                          const Spacer(),
                          const EnjoyPillBadge(label: 'Quiet'),
                          const SizedBox(width: 8),
                          const EnjoyPillBadge(
                            label: 'Emphasized',
                            emphasized: true,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Deterministic bundled-font golden fixture.',
                        style: Theme.of(
                          context,
                        ).textTheme.bodyMedium?.copyWith(color: t.ink2),
                      ),
                      const SizedBox(height: 20),
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          EnjoyButton.brand(
                            icon: EnjoyIcons.playCircle,
                            onPressed: () {},
                            child: const Text('Brand'),
                          ),
                          EnjoyButton.primary(
                            onPressed: () {},
                            child: const Text('Primary'),
                          ),
                          EnjoyButton.secondary(
                            onPressed: () {},
                            child: const Text('Secondary'),
                          ),
                          EnjoyButton.ghost(
                            onPressed: () {},
                            child: const Text('Ghost'),
                          ),
                          EnjoyButton.destructive(
                            onPressed: () {},
                            child: const Text('Delete'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          EnjoySwitch(value: false, onChanged: (_) {}),
                          const SizedBox(width: 12),
                          EnjoySwitch(value: true, onChanged: (_) {}),
                          const Spacer(),
                          Text(
                            '00:42 / 05:49',
                            style: enjoyMonoStyle(
                              context,
                              size: 13,
                              weight: FontWeight.w500,
                              color: t.ink3,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    ),
  );
}

Future<void> _pumpPrimitivesGolden(
  WidgetTester tester, {
  required Brightness brightness,
  required String goldenFile,
}) async {
  tester.view.physicalSize = const Size(760, 320);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  final previousDisableShadows = debugDisableShadows;
  debugDisableShadows = false;
  addTearDown(() => debugDisableShadows = previousDisableShadows);

  await tester.pumpWidget(
    RepaintBoundary(
      key: const ValueKey<String>('golden-root'),
      child: _duetPrimitivesBoard(brightness),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));

  await expectLater(
    find.byKey(const ValueKey<String>('golden-root')),
    matchesGoldenFile(goldenFile),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await _loadBundledManifestFonts();
  });

  group('Duet component goldens (Linux)', () {
    testWidgets(
      'duet primitives light theme',
      (tester) => _pumpPrimitivesGolden(
        tester,
        brightness: Brightness.light,
        goldenFile: 'goldens/duet_primitives_light.png',
      ),
      skip: !Platform.isLinux,
    );

    testWidgets(
      'duet primitives dark theme',
      (tester) => _pumpPrimitivesGolden(
        tester,
        brightness: Brightness.dark,
        goldenFile: 'goldens/duet_primitives_dark.png',
      ),
      skip: !Platform.isLinux,
    );

    testWidgets('library shell desktop dark fixture', (tester) async {
      tester.view.physicalSize = const Size(1280, 760);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final previousDisableShadows = debugDisableShadows;
      debugDisableShadows = false;
      addTearDown(() => debugDisableShadows = previousDisableShadows);

      final db = memoryDb();
      addTearDown(db.close);

      final router = GoRouter(
        initialLocation: '/library',
        routes: [
          ShellRoute(
            builder: (context, state, child) => RootShell(child: child),
            routes: [
              GoRoute(
                path: '/library',
                builder: (_, _) => const LibraryScreen(),
              ),
            ],
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        RepaintBoundary(
          key: const ValueKey<String>('golden-library-root'),
          child: sceneApp(
            router: router,
            brightness: Brightness.dark,
            overrides: [...baseOverrides(db), ...libraryOverrides()],
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      await expectLater(
        find.byKey(const ValueKey<String>('golden-library-root')),
        matchesGoldenFile('goldens/duet_library_desktop_dark.png'),
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    }, skip: !Platform.isLinux);
  });
}
