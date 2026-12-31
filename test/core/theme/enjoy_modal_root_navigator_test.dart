import 'dart:async';

import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

ThemeData _theme() {
  final scheme = ColorScheme.fromSeed(seedColor: Colors.teal);
  return ThemeData(
    colorScheme: scheme,
    extensions: [EnjoyThemeTokens.build(scheme)],
  );
}

/// Nested shell navigator under MaterialApp's root navigator (ShellRoute shape).
Widget _shellUnderRoot({
  required GlobalKey<NavigatorState> rootKey,
  required GlobalKey<NavigatorState> shellKey,
  required Widget home,
}) {
  return MaterialApp(
    theme: _theme(),
    navigatorKey: rootKey,
    home: Navigator(
      key: shellKey,
      onGenerateRoute: (settings) {
        return MaterialPageRoute<void>(builder: (_) => home);
      },
    ),
  );
}

void main() {
  testWidgets('showEnjoyDialog defaults to the root navigator', (tester) async {
    final rootKey = GlobalKey<NavigatorState>();
    final shellKey = GlobalKey<NavigatorState>();

    await tester.pumpWidget(
      _shellUnderRoot(
        rootKey: rootKey,
        shellKey: shellKey,
        home: Builder(
          builder: (shellContext) {
            return Scaffold(
              body: TextButton(
                onPressed: () {
                  unawaited(
                    showEnjoyDialog<void>(
                      context: shellContext,
                      builder: (ctx) =>
                          const AlertDialog(title: Text('enjoy-dialog')),
                    ),
                  );
                },
                child: const Text('open'),
              ),
            );
          },
        ),
      ),
    );

    expect(rootKey.currentState!.canPop(), isFalse);
    expect(shellKey.currentState!.canPop(), isFalse);

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('enjoy-dialog'), findsOneWidget);
    expect(rootKey.currentState!.canPop(), isTrue);
    expect(shellKey.currentState!.canPop(), isFalse);
  });

  testWidgets('showEnjoySheet defaults to the root navigator', (tester) async {
    final rootKey = GlobalKey<NavigatorState>();
    final shellKey = GlobalKey<NavigatorState>();

    await tester.pumpWidget(
      _shellUnderRoot(
        rootKey: rootKey,
        shellKey: shellKey,
        home: Builder(
          builder: (shellContext) {
            return Scaffold(
              body: TextButton(
                onPressed: () {
                  unawaited(
                    showEnjoySheet<void>(
                      context: shellContext,
                      builder: (ctx) => const SizedBox(
                        height: 120,
                        child: Center(child: Text('enjoy-sheet')),
                      ),
                    ),
                  );
                },
                child: const Text('open'),
              ),
            );
          },
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('enjoy-sheet'), findsOneWidget);
    expect(rootKey.currentState!.canPop(), isTrue);
    expect(shellKey.currentState!.canPop(), isFalse);
  });

  testWidgets('useRootNavigator false keeps the modal on the shell navigator', (
    tester,
  ) async {
    final rootKey = GlobalKey<NavigatorState>();
    final shellKey = GlobalKey<NavigatorState>();

    await tester.pumpWidget(
      _shellUnderRoot(
        rootKey: rootKey,
        shellKey: shellKey,
        home: Builder(
          builder: (shellContext) {
            return Scaffold(
              body: TextButton(
                onPressed: () {
                  unawaited(
                    showEnjoyDialog<void>(
                      context: shellContext,
                      useRootNavigator: false,
                      builder: (ctx) =>
                          const AlertDialog(title: Text('shell-dialog')),
                    ),
                  );
                },
                child: const Text('open'),
              ),
            );
          },
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('shell-dialog'), findsOneWidget);
    expect(rootKey.currentState!.canPop(), isFalse);
    expect(shellKey.currentState!.canPop(), isTrue);
  });

  testWidgets(
    'dark showEnjoySheet uses a top-only hairline without side strokes',
    (tester) async {
      final scheme = ColorScheme.fromSeed(
        seedColor: Colors.teal,
        brightness: Brightness.dark,
      );
      final tokens = EnjoyThemeTokens.build(scheme);

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            colorScheme: scheme,
            brightness: Brightness.dark,
            extensions: [tokens],
          ),
          home: Builder(
            builder: (ctx) => Scaffold(
              body: TextButton(
                onPressed: () {
                  unawaited(
                    showEnjoySheet<void>(
                      context: ctx,
                      builder: (_) => const SizedBox(
                        height: 120,
                        child: Center(child: Text('dark-sheet')),
                      ),
                    ),
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      final bottomSheet = tester.widget<BottomSheet>(find.byType(BottomSheet));
      final shape = bottomSheet.shape! as RoundedSuperellipseBorder;
      expect(shape.side, BorderSide.none);

      final hairlineFinder = find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byWidgetPredicate(
          (w) =>
              w is CustomPaint &&
              debugSheetTopHairline(w.foregroundPainter) != null,
        ),
      );
      expect(hairlineFinder, findsOneWidget);
      final paint = tester.widget<CustomPaint>(hairlineFinder);
      final hairline = debugSheetTopHairline(paint.foregroundPainter)!;
      expect(hairline.color, tokens.line);
      expect(hairline.radius, tokens.radius2xl);
      expect(tester.takeException(), isNull);
    },
  );
}
