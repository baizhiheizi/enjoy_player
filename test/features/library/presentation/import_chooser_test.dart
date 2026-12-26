import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_option_row.dart';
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

  testWidgets('mobile opens the bottom sheet', (tester) async {
    await tester.pumpWidget(_harness());
    await tester.tap(find.text('Import'));
    await tester.pumpAndSettle();

    expect(find.byType(EnjoyOptionRow), findsNWidgets(3));
    expect(find.byType(PopupMenuItem<int>), findsNothing);
  });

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
