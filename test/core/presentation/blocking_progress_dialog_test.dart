import 'dart:async';

import 'package:enjoy_player/core/presentation/blocking_progress_dialog.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalMaterialLocalizations, GlobalCupertinoLocalizations;
import 'package:material_ui/material_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_test/flutter_test.dart';

Widget _wrap({required Future<void> Function(BuildContext context) onPress}) {
  final scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF7B61FF),
    brightness: Brightness.dark,
  );
  return MaterialApp(
    theme: ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      brightness: Brightness.dark,
      extensions: [EnjoyThemeTokens.build(scheme)],
    ),
    locale: const Locale('en', 'US'),
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      body: Center(
        child: Builder(
          builder: (context) => FilledButton(
            onPressed: () => onPress(context),
            child: const Text('Start'),
          ),
        ),
      ),
    ),
  );
}

Future<void> _pumpUntil(WidgetTester tester, bool Function() ready) async {
  for (var i = 0; i < 16 && !ready(); i++) {
    await tester.pump(const Duration(milliseconds: 60));
  }
}

void main() {
  testWidgets(
    'shows the dialog while work runs, dismisses it, then unlocks navigation',
    (tester) async {
      final workGate = Completer<String>();
      final done = Completer<String?>();
      var workStarted = false;

      await tester.pumpWidget(
        _wrap(
          onPress: (context) async {
            final result = await runWithBlockingProgress<String>(
              context: context,
              label: (l10n) => l10n.craftCraftingProgress,
              work: () {
                workStarted = true;
                return workGate.future;
              },
            );
            done.complete(result);
          },
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Start'));
      await tester.pump();
      expect(workStarted, isTrue);
      expect(find.text('Crafting your audio…'), findsOneWidget);
      expect(find.byType(AlertDialog), findsOneWidget);

      workGate.complete('media-id');
      await _pumpUntil(tester, () => done.isCompleted);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));

      expect(done.isCompleted, isTrue);
      expect(await done.future, 'media-id');
      expect(find.byType(AlertDialog), findsNothing);

      final navigator = tester.state<NavigatorState>(
        find.byType(Navigator).first,
      );
      unawaited(
        navigator.push(
          MaterialPageRoute<void>(
            builder: (_) => const Scaffold(body: Text('Next page')),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Next page'), findsOneWidget);
    },
  );

  testWidgets(
    'dismisses the dialog even when work throws and the error reaches the caller',
    (tester) async {
      final workGate = Completer<void>();
      final done = Completer<void>();
      final errors = <Object>[];

      await tester.pumpWidget(
        _wrap(
          onPress: (context) async {
            try {
              await runWithBlockingProgress<void>(
                context: context,
                label: (l10n) => l10n.craftCraftingProgress,
                work: () => workGate.future,
              );
            } catch (e) {
              errors.add(e);
            }
            done.complete();
          },
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Start'));
      await tester.pump();
      expect(find.byType(AlertDialog), findsOneWidget);

      workGate.completeError(StateError('boom'));
      await _pumpUntil(tester, () => done.isCompleted);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));

      expect(done.isCompleted, isTrue);
      expect(errors.single, isA<StateError>());
      expect(find.byType(AlertDialog), findsNothing);
    },
  );
}
