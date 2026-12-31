import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/features/lookup/presentation/widgets/lookup_error_row.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalCupertinoLocalizations, GlobalMaterialLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _wrap(Widget child) {
  return MaterialApp(
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: child),
  );
}

Future<void> _pump(WidgetTester tester, Widget child) async {
  await tester.pumpWidget(_wrap(child));
  await tester.pump();
}

void main() {
  test('lookupErrorUserMessage maps AuthFailure to sign-in message', () async {
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    expect(
      lookupErrorUserMessage(const AuthFailure('ignored'), l10n),
      l10n.lookupCloudRequiresSignIn,
    );
  });

  test('lookupErrorUserMessage prefers AppFailure.message', () async {
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    expect(
      lookupErrorUserMessage(const NetworkFailure('net down'), l10n),
      'net down',
    );
  });

  test(
    'lookupErrorUserMessage falls back to error.toString() for unknown types',
    () async {
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));
      expect(lookupErrorUserMessage('plain string', l10n), 'plain string');
      expect(lookupErrorUserMessage(42, l10n), '42');
    },
  );

  testWidgets('renders message and a Retry button', (tester) async {
    await _pump(
      tester,
      LookupErrorRow(message: 'Dictionary provider offline', onRetry: () {}),
    );

    expect(find.text('Dictionary provider offline'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.byIcon(EnjoyIcons.error), findsOneWidget);
    expect(find.byType(EnjoyButton), findsOneWidget);
    expect(find.byType(LoadingIcon), findsNothing);
    expect(find.byIcon(EnjoyIcons.refresh), findsOneWidget);
  });

  testWidgets('tapping Retry invokes onRetry exactly once', (tester) async {
    var taps = 0;
    await _pump(tester, LookupErrorRow(message: 'boom', onRetry: () => taps++));

    await tester.tap(find.text('Retry'));
    await tester.pump();
    expect(taps, 1);
  });

  testWidgets('tapping Retry disables button while isRetrying is true', (
    tester,
  ) async {
    var taps = 0;
    await _pump(
      tester,
      LookupErrorRow(message: 'boom', onRetry: () => taps++, isRetrying: true),
    );

    final button = tester.widget<EnjoyButton>(find.byType(EnjoyButton));
    expect(button.onPressed, isNull);
    expect(find.byType(LoadingIcon), findsOneWidget);
    await tester.tap(find.byType(EnjoyButton), warnIfMissed: false);
    await tester.pump();
    expect(taps, 0);
  });

  testWidgets('didUpdateWidget resets _tapLatched when isRetrying flips back', (
    tester,
  ) async {
    var taps = 0;
    Widget build({required bool isRetrying}) {
      return LookupErrorRow(
        message: 'boom',
        onRetry: () => taps++,
        isRetrying: isRetrying,
      );
    }

    await tester.pumpWidget(_wrap(build(isRetrying: false)));
    await tester.pump();
    await tester.tap(find.text('Retry'));
    await tester.pump();
    final latchedButton = tester.widget<EnjoyButton>(find.byType(EnjoyButton));
    expect(latchedButton.onPressed, isNull);
    expect(
      find.byType(LoadingIcon),
      findsOneWidget,
      reason: '_tapLatched keeps the row busy after a tap',
    );

    await tester.pumpWidget(_wrap(build(isRetrying: true)));
    await tester.pump();
    expect(find.byType(LoadingIcon), findsOneWidget);

    await tester.pumpWidget(_wrap(build(isRetrying: false)));
    await tester.pump();
    final afterButton = tester.widget<EnjoyButton>(find.byType(EnjoyButton));
    expect(afterButton.onPressed, isNotNull);
    expect(find.byType(LoadingIcon), findsNothing);

    await tester.tap(find.text('Retry'));
    await tester.pump();
    expect(taps, 2);
  });
}
