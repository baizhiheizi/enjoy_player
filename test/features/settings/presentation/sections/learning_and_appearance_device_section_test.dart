import 'package:drift/native.dart';
import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_segmented_control.dart';
import 'package:enjoy_player/core/theme/widgets/error_state.dart';
import 'package:enjoy_player/core/theme/widgets/settings_row.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/settings/domain/settings_search_entry.dart';
import 'package:enjoy_player/features/settings/presentation/settings_section_spec.dart';
import 'package:enjoy_player/features/settings/presentation/widgets/sections/appearance_device_section.dart';
import 'package:enjoy_player/features/settings/presentation/widgets/sections/learning_language_section.dart';
import 'package:enjoy_player/features/shadow_reading/application/recording_input_device_controller.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:flutter/foundation.dart';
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

class _SignedInAuthCtrl extends AuthCtrl {
  @override
  Future<AuthState> build() async => const AuthSignedIn(profile: _profile);
}

class _SeededPrefsCtrl extends AppPreferencesCtrl {
  _SeededPrefsCtrl(this.learningLanguage);

  final String learningLanguage;

  @override
  Future<AppPreferencesState> build() async {
    return AppPreferencesState.initial.copyWith(
      learningLanguage: learningLanguage,
    );
  }
}

class _FailingPrefsCtrl extends AppPreferencesCtrl {
  @override
  Future<AppPreferencesState> build() async =>
      Future<AppPreferencesState>.error(StateError('prefs load failed'));
}

Widget _harness({
  required AppDatabase db,
  required Widget child,
  AppPreferencesCtrl Function()? prefsFactory,
}) {
  final scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF7B61FF),
    brightness: Brightness.dark,
  );
  return ProviderScope(
    overrides: [
      deviceGlobalAppDatabaseProvider.overrideWithValue(db),
      appDatabaseProvider.overrideWithValue(db),
      authCtrlProvider.overrideWith(_SignedInAuthCtrl.new),
      appPreferencesCtrlProvider.overrideWith(
        prefsFactory ?? () => _SeededPrefsCtrl('en-US'),
      ),
      recordingInputDeviceCtrlProvider.overrideWith(
        FakeRecordingInputDeviceCtrl.new,
      ),
    ],
    child: MaterialApp(
      theme: ThemeData(
        colorScheme: scheme,
        useMaterial3: true,
        brightness: Brightness.dark,
        extensions: [EnjoyThemeTokens.build(scheme)],
      ),
      locale: const Locale('en', 'US'),
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: SingleChildScrollView(child: child)),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;

  setUp(() {
    db = AppDatabase(executor: NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  testWidgets(
    'Learning & Language shows daily goal and instant-apply languages',
    (tester) async {
      await tester.pumpWidget(
        _harness(db: db, child: const LearningLanguageSectionBody()),
      );
      await tester.pumpAndSettle();

      final l10n = await AppLocalizations.delegate.load(
        const Locale('en', 'US'),
      );
      expect(find.text(l10n.profileSectionGoal), findsOneWidget);
      expect(find.text(l10n.profileGoalPresetMinutes(30)), findsOneWidget);
      expect(
        find.text(l10n.settingsAppearanceLearningLanguage),
        findsOneWidget,
      );
      expect(find.text(l10n.settingsAppearanceNativeLanguage), findsOneWidget);
      expect(find.text(l10n.settingsAppearanceDisplayLanguage), findsOneWidget);

      await tester.tap(find.text(l10n.settingsAppearanceDisplayLanguage));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.settingsLanguageOptionEnUs).last);
      await tester.pumpAndSettle();

      final displayRow = find.ancestor(
        of: find.text(l10n.settingsAppearanceDisplayLanguage),
        matching: find.byType(SettingsRow),
      );
      expect(
        find.descendant(
          of: displayRow,
          matching: find.text(l10n.settingsLanguageOptionEnUs),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets('Learning & Language shows ErrorState when prefs fail to load', (
    tester,
  ) async {
    await tester.pumpWidget(
      _harness(
        db: db,
        child: const LearningLanguageSectionBody(),
        prefsFactory: _FailingPrefsCtrl.new,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(ErrorState), findsOneWidget);
  });

  testWidgets(
    'Appearance & Device switches theme inline and hides shortcuts on mobile',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      try {
        await tester.pumpWidget(
          _harness(db: db, child: const AppearanceDeviceSectionBody()),
        );
        await tester.pumpAndSettle();

        final l10n = await AppLocalizations.delegate.load(
          const Locale('en', 'US'),
        );
        final spec = settingsSectionSpecById(
          SettingsSectionIds.appearanceDevice,
        )!;
        expect(spec.hint(l10n), l10n.settingsSectionAppearanceDeviceHintMobile);
        expect(spec.hint(l10n).toLowerCase(), isNot(contains('shortcut')));
        expect(find.text(l10n.settingsAppearanceTheme), findsOneWidget);
        expect(find.text(l10n.settingsRecordingMicTitle), findsOneWidget);
        expect(find.text(l10n.settingsKeyboardOpenCheatsheet), findsNothing);
        expect(find.text(l10n.settingsKeyboardCustomizeTitle), findsNothing);

        await tester.tap(find.text(l10n.settingsAppearanceThemeLight));
        await tester.pumpAndSettle();
        expect(find.byIcon(EnjoyIcons.sun), findsOneWidget);
        final thumb = enjoySegmentThumbDecoration(
          tester.element(find.byType(AppearanceDeviceSectionBody)),
        );
        expect(thumb.shadows, isNull);
        expect(
          (thumb.shape as RoundedSuperellipseBorder).side,
          BorderSide.none,
        );
        expect(tester.takeException(), isNull);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    },
  );
}
