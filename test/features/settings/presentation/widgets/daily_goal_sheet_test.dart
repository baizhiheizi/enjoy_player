import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/settings/presentation/widgets/daily_goal_sheet.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../fakes/fakes.dart';

const _profile = UserProfile(
  id: 'user-1',
  email: 'reader@example.com',
  name: 'Reader',
  goal: 30,
);

Widget _harness({required FakeAuthCtrl auth}) {
  final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF));
  return ProviderScope(
    overrides: [authCtrlProvider.overrideWith(() => auth)],
    child: MaterialApp(
      theme: ThemeData(
        colorScheme: scheme,
        useMaterial3: true,
        extensions: [EnjoyThemeTokens.build(scheme)],
      ),
      locale: const Locale('en', 'US'),
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Consumer(
          builder: (context, ref, _) => Center(
            child: ElevatedButton(
              onPressed: () =>
                  showDailyGoalSheet(context, ref, currentGoal: _profile.goal),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('tapping a preset saves immediately and closes the sheet', (
    tester,
  ) async {
    final auth = FakeAuthCtrl.signedIn(profile: _profile);
    await tester.pumpWidget(_harness(auth: auth));
    await tester.pumpAndSettle();

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey<String>('goal-preset-60')));
    await tester.pumpAndSettle();

    expect(auth.lastUpdateRequest()?.goal, 60);
    expect(
      find.byKey(const ValueKey<String>('daily-goal-input')),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('custom input validates 1-480 and auto-saves after debounce', (
    tester,
  ) async {
    final auth = FakeAuthCtrl.signedIn(profile: _profile);
    await tester.pumpWidget(_harness(auth: auth));
    await tester.pumpAndSettle();

    final l10n = await AppLocalizations.delegate.load(const Locale('en', 'US'));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    final input = find.byKey(const ValueKey<String>('daily-goal-input'));
    await tester.enterText(input, '999');
    await tester.pump();
    expect(find.text(l10n.profileGoalRangeError), findsOneWidget);
    expect(auth.lastUpdateRequest(), isNull);

    await tester.enterText(input, '25m');
    await tester.pump();
    expect(tester.widget<TextFormField>(input).controller?.text, '25');
    expect(find.text(l10n.profileGoalRangeError), findsNothing);

    await tester.pump(const Duration(milliseconds: 650));
    await tester.pumpAndSettle();
    expect(auth.lastUpdateRequest()?.goal, 25);
  });

  testWidgets('save failure keeps sheet open and surfaces error notice', (
    tester,
  ) async {
    final auth = FakeAuthCtrl.signedIn(
      profile: _profile,
      updateProfileError: const AuthFailure(
        'save failed',
        code: AuthFailureCode.serverError,
      ),
    );
    await tester.pumpWidget(_harness(auth: auth));
    await tester.pumpAndSettle();

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey<String>('goal-preset-15')));
    await tester.pumpAndSettle();

    expect(find.text('save failed'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('daily-goal-input')),
      findsOneWidget,
    );
  });
}
