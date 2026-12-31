import 'dart:async';

import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/error_state.dart';
import 'package:enjoy_player/core/theme/widgets/skeleton.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:enjoy_player/shell/profile/profile_preferences_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../fakes/fakes.dart';

class _LoadingPrefsCtrl extends AppPreferencesCtrl {
  @override
  Future<AppPreferencesState> build() =>
      Completer<AppPreferencesState>().future;
}

class _ErrorPrefsCtrl extends AppPreferencesCtrl {
  @override
  Future<AppPreferencesState> build() async => throw StateError('prefs failed');
}

const _profile = UserProfile(
  id: 'user-1',
  email: 'reader@example.com',
  name: 'Reader',
  goal: 30,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('preferences has no username field', (tester) async {
    final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authCtrlProvider.overrideWith(
            () => FakeAuthCtrl.signedIn(profile: _profile),
          ),
          appPreferencesCtrlProvider.overrideWith(
            () => FakeAppPreferencesCtrl(
              initial: const AppPreferencesState(
                locale: Locale('zh', 'CN'),
                learningLanguage: 'en-US',
                nativeLanguage: 'zh-CN',
              ),
            ),
          ),
        ],
        child: MaterialApp(
          theme: ThemeData(
            colorScheme: scheme,
            useMaterial3: true,
            extensions: [EnjoyThemeTokens.build(scheme)],
          ),
          locale: const Locale('en', 'US'),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const ProfilePreferencesScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final l10n = await AppLocalizations.delegate.load(const Locale('en', 'US'));

    expect(find.text(l10n.profileFieldName), findsNothing);
    expect(find.text(l10n.profileFieldGoal), findsOneWidget);
  });

  testWidgets(
    'display and native dropdowns prompt for confirmation when changing to a third language',
    (tester) async {
      final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authCtrlProvider.overrideWith(
              () => FakeAuthCtrl.signedIn(profile: _profile),
            ),
            appPreferencesCtrlProvider.overrideWith(
              () => FakeAppPreferencesCtrl(
                initial: const AppPreferencesState(
                  locale: Locale('zh', 'CN'),
                  learningLanguage: 'en-US',
                  nativeLanguage: 'zh-CN',
                ),
              ),
            ),
          ],
          child: MaterialApp(
            theme: ThemeData(
              colorScheme: scheme,
              useMaterial3: true,
              extensions: [EnjoyThemeTokens.build(scheme)],
            ),
            locale: const Locale('en', 'US'),
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const ProfilePreferencesScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final l10n = await AppLocalizations.delegate.load(
        const Locale('en', 'US'),
      );

      await tester.tap(
        find.byKey(const ValueKey<String>('profile-locale-zh-CN')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.settingsLanguageOptionJaJp).last);
      await tester.pumpAndSettle();

      expect(find.text(l10n.settingsLanguageSyncDialogTitle), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey<String>('profile-locale-zh-CN')),
        findsOneWidget,
      );

      await tester.tap(
        find.byKey(const ValueKey<String>('profile-locale-zh-CN')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.settingsLanguageOptionJaJp).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.settingsLanguageSyncConfirmAction));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey<String>('profile-locale-ja-JP')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('profile-native-ja-JP')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'goal presets, digits-only filter, 1-480 validation, and save error handling work',
    (tester) async {
      final auth = FakeAuthCtrl.signedIn(profile: _profile);
      final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authCtrlProvider.overrideWith(() => auth),
            appPreferencesCtrlProvider.overrideWith(FakeAppPreferencesCtrl.new),
          ],
          child: MaterialApp(
            theme: ThemeData(
              colorScheme: scheme,
              useMaterial3: true,
              extensions: [EnjoyThemeTokens.build(scheme)],
            ),
            locale: const Locale('en', 'US'),
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const ProfilePreferencesScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final l10n = await AppLocalizations.delegate.load(
        const Locale('en', 'US'),
      );
      expect(find.text(l10n.profileLanguagesApplyImmediately), findsOneWidget);

      final goalField = find.byKey(
        const ValueKey<String>('profile-goal-input'),
      );
      await tester.enterText(goalField, '999');
      await tester.pump();
      await tester.tap(find.widgetWithText(EnjoyButton, l10n.profileSave));
      await tester.pump();
      expect(find.text(l10n.profileGoalRangeError), findsOneWidget);
      expect(auth.lastUpdateRequest(), isNull);

      await tester.enterText(goalField, '15m');
      await tester.pump();
      expect(tester.widget<TextFormField>(goalField).controller?.text, '15');

      await tester.tap(find.byKey(const ValueKey<String>('goal-preset-60')));
      await tester.pump();
      expect(tester.widget<TextFormField>(goalField).controller?.text, '60');

      await tester.tap(find.widgetWithText(EnjoyButton, l10n.profileSave));
      await tester.pumpAndSettle();
      expect(auth.lastUpdateRequest()?.goal, 60);
    },
  );

  testWidgets('languages loading uses Skeleton and error uses ErrorState', (
    tester,
  ) async {
    final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF));
    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey<String>('prefs-loading'),
        overrides: [
          authCtrlProvider.overrideWith(
            () => FakeAuthCtrl.signedIn(profile: _profile),
          ),
          appPreferencesCtrlProvider.overrideWith(_LoadingPrefsCtrl.new),
        ],
        child: MaterialApp(
          theme: ThemeData(
            colorScheme: scheme,
            extensions: [EnjoyThemeTokens.build(scheme)],
          ),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const ProfilePreferencesScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(find.byType(Skeleton), findsWidgets);

    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey<String>('prefs-error'),
        overrides: [
          authCtrlProvider.overrideWith(
            () => FakeAuthCtrl.signedIn(profile: _profile),
          ),
          appPreferencesCtrlProvider.overrideWith(_ErrorPrefsCtrl.new),
        ],
        child: MaterialApp(
          theme: ThemeData(
            colorScheme: scheme,
            extensions: [EnjoyThemeTokens.build(scheme)],
          ),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const ProfilePreferencesScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ErrorState), findsOneWidget);
  });
}
