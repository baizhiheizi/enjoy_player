import 'dart:async';

import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/update_profile_request.dart';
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

class _TrackingAuthCtrl extends FakeAuthCtrl {
  _TrackingAuthCtrl({this.gate}) : super.signedIn(profile: _profile);

  final Completer<void>? gate;
  final List<int?> savedGoals = <int?>[];

  @override
  Future<void> updateProfile(UpdateProfileRequest request) async {
    savedGoals.add(request.goal);
    final completer = gate;
    if (completer != null) {
      await completer.future;
    }
    await super.updateProfile(request);
  }
}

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

  testWidgets('closing before debounce expires flushes valid edit once', (
    tester,
  ) async {
    final auth = _TrackingAuthCtrl();
    await tester.pumpWidget(_harness(auth: auth));
    await tester.pumpAndSettle();

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    final input = find.byKey(const ValueKey<String>('daily-goal-input'));
    await tester.enterText(input, '25');
    await tester.pump(const Duration(milliseconds: 200));
    expect(auth.savedGoals, isEmpty);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 700));

    expect(auth.savedGoals, [25]);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'flushed pending save failure after dismissal surfaces error notice',
    (tester) async {
      final auth = FakeAuthCtrl.signedIn(
        profile: _profile,
        updateProfileError: const AuthFailure(
          'save failed offline',
          code: AuthFailureCode.serverError,
        ),
      );
      await tester.pumpWidget(_harness(auth: auth));
      await tester.pumpAndSettle();

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      final input = find.byKey(const ValueKey<String>('daily-goal-input'));
      await tester.enterText(input, '25');
      await tester.pump(const Duration(milliseconds: 200));

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(auth.lastUpdateRequest()?.goal, 25);
      expect(find.text('save failed offline'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'generic error completing after sheet fully unmounts shows fallback notice cleanly',
    (tester) async {
      final gate = Completer<void>();
      final auth = _TrackingAuthCtrl(gate: gate);
      await tester.pumpWidget(_harness(auth: auth));
      await tester.pumpAndSettle();

      final l10n = await AppLocalizations.delegate.load(
        const Locale('en', 'US'),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      final input = find.byKey(const ValueKey<String>('daily-goal-input'));
      await tester.enterText(input, '40');
      await tester.pump(const Duration(milliseconds: 200));

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('daily-goal-input')),
        findsNothing,
      );

      gate.completeError(StateError('network down'));
      await tester.pump();
      await tester.pump();
      await tester.pumpAndSettle();

      expect(auth.savedGoals, [40]);
      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.text(l10n.errorGenericLoadFailed), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'completing a delayed save during dismissal does not pop the underlying route',
    (tester) async {
      final gate = Completer<void>();
      final auth = _TrackingAuthCtrl(gate: gate);
      final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF));
      await tester.pumpWidget(
        ProviderScope(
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
              body: Builder(
                builder: (context) => Center(
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.of(context).push<void>(
                        MaterialPageRoute<void>(
                          builder: (_) => Scaffold(
                            body: Consumer(
                              builder: (ctx, ref, _) => Center(
                                child: ElevatedButton(
                                  onPressed: () => showDailyGoalSheet(
                                    ctx,
                                    ref,
                                    currentGoal: _profile.goal,
                                  ),
                                  child: const Text('open-sheet'),
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                    child: const Text('push-host'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('push-host'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('open-sheet'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey<String>('goal-preset-60')));
      await tester.pump();
      expect(auth.savedGoals, [60]);

      await tester.binding.handlePopRoute();
      await tester.pump(const Duration(milliseconds: 50));

      gate.complete();
      await tester.pumpAndSettle();

      expect(find.text('open-sheet'), findsOneWidget);
      expect(find.text('push-host'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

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
