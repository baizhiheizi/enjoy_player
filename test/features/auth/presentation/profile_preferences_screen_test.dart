import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/core/application/language_preference_rules.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/auth/presentation/profile_preferences_screen.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';

const _profile = UserProfile(
  id: 'user-1',
  email: 'reader@example.com',
  name: 'Reader',
  goal: 30,
);

class _FakeAuthCtrl extends AuthCtrl {
  @override
  Future<AuthState> build() async => const AuthSignedIn(profile: _profile);
}

class _FakePrefsCtrl extends AppPreferencesCtrl {
  @override
  Future<AppPreferencesState> build() async => const AppPreferencesState(
    locale: Locale('zh', 'CN'),
    learningLanguage: 'en-US',
    nativeLanguage: 'zh-CN',
  );

  @override
  Future<void> applyLanguagePreferenceChangePlan(
    LanguagePreferenceChangePlan plan,
  ) async {
    final prev = await future;
    state = AsyncData(
      prev.copyWith(
        locale: plan.nextLocale,
        learningLanguage: plan.nextLearningLanguage,
        nativeLanguage: plan.nextNativeLanguage,
      ),
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('preferences has no username field', (tester) async {
    final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authCtrlProvider.overrideWith(_FakeAuthCtrl.new),
          appPreferencesCtrlProvider.overrideWith(_FakePrefsCtrl.new),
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
            authCtrlProvider.overrideWith(_FakeAuthCtrl.new),
            appPreferencesCtrlProvider.overrideWith(_FakePrefsCtrl.new),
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
}
