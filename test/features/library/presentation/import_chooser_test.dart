import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_option_row.dart';
import 'package:enjoy_player/core/theme/widgets/sheet_header.dart';
import 'package:enjoy_player/features/library/presentation/library_actions.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

Widget _harness() {
  final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF));
  return ProviderScope(
    child: MaterialApp(
      theme: ThemeData(
        colorScheme: scheme,
        extensions: [EnjoyThemeTokens.build(scheme)],
      ),
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Consumer(
          builder: (context, ref, _) => Center(
            child: Builder(
              builder: (anchor) => TextButton(
                onPressed: () =>
                    showImportChooser(context, ref, anchor: anchor),
                child: const Text('Import'),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('desktop drops a menu under the Import button', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    try {
      await tester.pumpWidget(_harness());
      await tester.tap(find.text('Import'));
      await tester.pumpAndSettle();

      expect(find.byType(EnjoyOptionRow), findsNWidgets(3));
      expect(find.text('From file…'), findsOneWidget);
      final menuTop = tester.getTopLeft(find.text('From file…')).dy;
      expect(
        menuTop,
        greaterThan(tester.getBottomLeft(find.text('Import')).dy),
      );
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('mobile opens the bottom sheet with SheetHeader', (tester) async {
    await tester.pumpWidget(_harness());
    await tester.tap(find.text('Import'));
    await tester.pumpAndSettle();

    expect(find.byType(SheetHeader), findsOneWidget);
    expect(find.byType(EnjoyOptionRow), findsNWidgets(3));
    expect(find.byType(PopupMenuItem<int>), findsNothing);
  });

  testWidgets(
    'desktop popover flips above near bottom and aligns start on wide anchor row',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF));
      try {
        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              theme: ThemeData(
                colorScheme: scheme,
                extensions: [EnjoyThemeTokens.build(scheme)],
              ),
              localizationsDelegates: appLocalizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: Scaffold(
                body: Align(
                  alignment: Alignment.bottomLeft,
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: SizedBox(
                      width: 520,
                      height: 48,
                      child: Consumer(
                        builder: (context, ref, _) => Builder(
                          builder: (anchor) => TextButton(
                            key: const ValueKey<String>('wide-bottom-anchor'),
                            onPressed: () =>
                                showImportChooser(context, ref, anchor: anchor),
                            child: const Text('Import row'),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final anchorFinder = find.byKey(
          const ValueKey<String>('wide-bottom-anchor'),
        );
        final anchorRect = tester.getRect(anchorFinder);
        await tester.tap(anchorFinder);
        await tester.pumpAndSettle();

        final popoverRect = tester.getRect(
          find.byKey(const ValueKey<String>('import-chooser-popover')),
        );
        expect(popoverRect.bottom, lessThanOrEqualTo(anchorRect.top));
        expect(popoverRect.left, closeTo(anchorRect.left, 2));
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    },
  );

  testWidgets(
    'zh locale shows localized Craft label instead of English Craft…',
    (tester) async {
      final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF));
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            locale: const Locale('zh'),
            theme: ThemeData(
              colorScheme: scheme,
              extensions: [EnjoyThemeTokens.build(scheme)],
            ),
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: Consumer(
                builder: (context, ref, _) => Center(
                  child: TextButton(
                    onPressed: () => showImportChooser(context, ref),
                    child: const Text('Open'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(find.text('随口练…'), findsOneWidget);
      expect(find.text('Craft…'), findsNothing);
    },
  );

  testWidgets(
    'desktop ignores menu selection after originating context unmounts',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      final showTrigger = ValueNotifier<bool>(true);
      addTearDown(showTrigger.dispose);
      final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF));
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (context, _) => Scaffold(
              body: ValueListenableBuilder<bool>(
                valueListenable: showTrigger,
                builder: (context, visible, _) {
                  if (!visible) return const SizedBox.shrink();
                  return Consumer(
                    builder: (btnCtx, ref, _) => Center(
                      child: Builder(
                        builder: (anchor) => TextButton(
                          onPressed: () =>
                              showImportChooser(btnCtx, ref, anchor: anchor),
                          child: const Text('Import'),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          GoRoute(
            path: '/craft',
            builder: (_, _) => const Scaffold(body: Text('CraftRoute')),
          ),
        ],
      );
      addTearDown(router.dispose);
      try {
        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp.router(
              routerConfig: router,
              theme: ThemeData(
                colorScheme: scheme,
                extensions: [EnjoyThemeTokens.build(scheme)],
              ),
              localizationsDelegates: appLocalizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
            ),
          ),
        );
        await tester.tap(find.text('Import'));
        await tester.pumpAndSettle();

        expect(find.text('Craft…'), findsOneWidget);
        showTrigger.value = false;
        await tester.pump();

        await tester.tap(find.text('Craft…'));
        await tester.pumpAndSettle();

        expect(find.text('CraftRoute'), findsNothing);
        expect(tester.takeException(), isNull);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    },
  );
}
