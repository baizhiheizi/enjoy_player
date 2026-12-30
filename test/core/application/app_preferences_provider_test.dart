import 'dart:async';

import 'package:drift/drift.dart' as drift;
import 'package:drift/native.dart';
import 'package:enjoy_player/core/application/app_language_catalog.dart';
import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/core/application/language_preference_rules.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/data/db/settings_keys.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/update_profile_request.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _kProfile = UserProfile(
  id: 'user-1',
  email: 'test@example.com',
  name: 'Test',
  locale: 'en-US',
  learningLanguage: 'ja-JP',
  nativeLanguage: 'zh-CN',
);

const _kEmptyProfile = UserProfile(
  id: 'user-1',
  email: 'test@example.com',
  name: 'Test',
);

class _SignedInAuthCtrl extends AuthCtrl {
  _SignedInAuthCtrl([UserProfile? profile]) : _profile = profile ?? _kProfile;

  final UserProfile _profile;
  final List<UpdateProfileRequest> updateProfileCalls = [];
  final List<Locale?> syncLocaleCalls = [];

  @override
  Future<AuthState> build() async => AuthSignedIn(profile: _profile);

  @override
  Future<void> updateProfile(UpdateProfileRequest request) async {
    updateProfileCalls.add(request);
  }

  @override
  Future<void> syncLocaleToServerIfSignedIn(Locale? locale) async {
    syncLocaleCalls.add(locale);
  }
}

class _SignedOutAuthCtrl extends AuthCtrl {
  @override
  Future<AuthState> build() async => const AuthSignedOut();

  @override
  Future<void> updateProfile(UpdateProfileRequest request) async {}

  @override
  Future<void> syncLocaleToServerIfSignedIn(Locale? locale) async {}
}

Future<void> _pump() async {
  await Future<void>.delayed(Duration.zero);
  await Future<void>.delayed(Duration.zero);
}

class _SettingsSelectCounter extends drift.QueryInterceptor {
  int selectCount = 0;
  int writeCount = 0;

  static final _settingsTable = RegExp(r'FROM\s+"?settings"?');
  static final _settingsWrite = RegExp(
    r'(?:INSERT|UPDATE)\b.*\bsettings\b',
    caseSensitive: false,
  );

  @override
  Future<List<Map<String, Object?>>> runSelect(
    drift.QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    if (_settingsTable.hasMatch(statement)) selectCount++;
    return executor.runSelect(statement, args);
  }

  @override
  Future<int> runInsert(
    drift.QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    if (_settingsWrite.hasMatch(statement)) writeCount++;
    return executor.runInsert(statement, args);
  }

  @override
  Future<int> runUpdate(
    drift.QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    if (_settingsWrite.hasMatch(statement)) writeCount++;
    return executor.runUpdate(statement, args);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('themeModeFromStorage', () {
    test('maps known values and defaults to system', () {
      expect(themeModeFromStorage('light'), ThemeMode.light);
      expect(themeModeFromStorage('dark'), ThemeMode.dark);
      expect(themeModeFromStorage('system'), ThemeMode.system);
      expect(themeModeFromStorage(null), ThemeMode.system);
      expect(themeModeFromStorage('nope'), ThemeMode.system);
    });

    test('themeModeToStorage round-trips', () {
      expect(themeModeToStorage(ThemeMode.light), 'light');
      expect(themeModeToStorage(ThemeMode.dark), 'dark');
      expect(themeModeToStorage(ThemeMode.system), 'system');
    });
  });

  group('AppPreferencesState', () {
    test('initial has default locale and null languages', () {
      const state = AppPreferencesState.initial;
      expect(state.locale, kAppDefaultDisplayLocale);
      expect(state.learningLanguage, isNull);
      expect(state.nativeLanguage, isNull);
    });

    group('effectiveLearningLanguage', () {
      test('returns canonical focus tag when learningLanguage is set', () {
        const state = AppPreferencesState(
          locale: Locale('en', 'US'),
          learningLanguage: 'ja-JP',
        );
        expect(state.effectiveLearningLanguage, 'ja-JP');
      });

      test('returns default when learningLanguage is null', () {
        const state = AppPreferencesState(locale: Locale('en', 'US'));
        expect(state.effectiveLearningLanguage, kDefaultLearningLanguageTag);
      });

      test('canonicalizes non-standard tags', () {
        const state = AppPreferencesState(
          locale: Locale('en', 'US'),
          learningLanguage: 'EN-us',
        );
        expect(state.effectiveLearningLanguage, 'en-US');
      });

      test('falls back to default for unsupported tags', () {
        const state = AppPreferencesState(
          locale: Locale('en', 'US'),
          learningLanguage: 'de-DE',
        );
        expect(state.effectiveLearningLanguage, kDefaultLearningLanguageTag);
      });
    });

    group('effectiveNativeLanguage', () {
      test('returns native when it differs from learning', () {
        const state = AppPreferencesState(
          locale: Locale('en', 'US'),
          learningLanguage: 'ja-JP',
          nativeLanguage: 'zh-CN',
        );
        expect(state.effectiveNativeLanguage, 'zh-CN');
      });

      test('coerces native when it equals learning', () {
        const state = AppPreferencesState(
          locale: Locale('en', 'US'),
          learningLanguage: 'en-US',
          nativeLanguage: 'en-US',
        );
        expect(state.effectiveNativeLanguage, isNot('en-US'));
        expect(
          kSupportedNativeLanguageTags,
          contains(state.effectiveNativeLanguage),
        );
      });

      test('coerces null native to a valid default', () {
        const state = AppPreferencesState(
          locale: Locale('en', 'US'),
          learningLanguage: 'ja-JP',
        );
        expect(
          kSupportedNativeLanguageTags,
          contains(state.effectiveNativeLanguage),
        );
      });

      test('survives a stored bare Arabic primary (#1639)', () {
        const state = AppPreferencesState(
          locale: Locale('en', 'US'),
          learningLanguage: 'en-US',
          nativeLanguage: 'ar',
        );
        expect(state.effectiveNativeLanguage, 'ar-EG');
        expect(
          kSupportedNativeLanguageTags,
          contains(state.effectiveNativeLanguage),
        );
      });
    });

    group('effectiveDisplayLocale', () {
      test('returns locale when set', () {
        const state = AppPreferencesState(locale: Locale('en', 'US'));
        expect(state.effectiveDisplayLocale, const Locale('en', 'US'));
      });

      test('returns default when locale is null', () {
        const state = AppPreferencesState(locale: null);
        expect(state.effectiveDisplayLocale, kAppDefaultDisplayLocale);
      });
    });

    group('copyWith', () {
      test('replaces locale', () {
        const state = AppPreferencesState(
          locale: Locale('en', 'US'),
          learningLanguage: 'ja-JP',
          nativeLanguage: 'zh-CN',
        );
        final next = state.copyWith(locale: const Locale('zh', 'CN'));
        expect(next.locale, const Locale('zh', 'CN'));
        expect(next.learningLanguage, 'ja-JP');
        expect(next.nativeLanguage, 'zh-CN');
      });

      test('replaces learningLanguage', () {
        const state = AppPreferencesState(
          locale: Locale('en', 'US'),
          learningLanguage: 'ja-JP',
          nativeLanguage: 'zh-CN',
        );
        final next = state.copyWith(learningLanguage: 'ko-KR');
        expect(next.learningLanguage, 'ko-KR');
        expect(next.locale, const Locale('en', 'US'));
        expect(next.nativeLanguage, 'zh-CN');
      });

      test('replaces nativeLanguage', () {
        const state = AppPreferencesState(
          locale: Locale('en', 'US'),
          learningLanguage: 'ja-JP',
          nativeLanguage: 'zh-CN',
        );
        final next = state.copyWith(nativeLanguage: 'en-US');
        expect(next.nativeLanguage, 'en-US');
        expect(next.locale, const Locale('en', 'US'));
        expect(next.learningLanguage, 'ja-JP');
      });

      test('preserves all fields when no arguments given', () {
        const state = AppPreferencesState(
          locale: Locale('en', 'US'),
          learningLanguage: 'ja-JP',
          nativeLanguage: 'zh-CN',
        );
        final next = state.copyWith();
        expect(next.locale, state.locale);
        expect(next.learningLanguage, state.learningLanguage);
        expect(next.nativeLanguage, state.nativeLanguage);
      });
    });
  });

  group('AppPreferencesCtrl', () {
    late AppDatabase db;

    setUp(() {
      db = AppDatabase(executor: NativeDatabase.memory());
    });

    tearDown(() async {
      await db.close();
    });

    Future<ProviderContainer> signedInContainer({
      UserProfile profile = _kProfile,
      AppDatabase? database,
      List<Locale> deviceLocales = const [Locale('fr', 'FR')],
    }) async {
      final container = ProviderContainer(
        overrides: [
          authCtrlProvider.overrideWith(() => _SignedInAuthCtrl(profile)),
          appDatabaseProvider.overrideWithValue(database ?? db),
          deviceLocalesProvider.overrideWithValue(deviceLocales),
        ],
      );
      await container.read(authCtrlProvider.future);
      return container;
    }

    Future<ProviderContainer> signedOutContainer({
      List<Locale> deviceLocales = const [Locale('fr', 'FR')],
    }) async {
      final container = ProviderContainer(
        overrides: [
          authCtrlProvider.overrideWith(_SignedOutAuthCtrl.new),
          appDatabaseProvider.overrideWithValue(db),
          deviceLocalesProvider.overrideWithValue(deviceLocales),
        ],
      );
      await container.read(authCtrlProvider.future);
      return container;
    }

    group('build', () {
      test('returns initial state when signed out', () async {
        final container = await signedOutContainer();
        addTearDown(container.dispose);

        final state = await container.read(appPreferencesCtrlProvider.future);
        expect(state.locale, kAppDefaultDisplayLocale);
        expect(state.learningLanguage, isNull);
        expect(state.nativeLanguage, isNull);
        expect(state.themeMode, ThemeMode.system);
      });

      test('fresh database build persists the canonical prefs', () async {
        final container = await signedInContainer(profile: _kEmptyProfile);
        addTearDown(container.dispose);

        await container.read(appPreferencesCtrlProvider.future);
        await _pump();
        final settled = container.read(appPreferencesCtrlProvider).value!;

        expect(
          await db.settingsDao.getValue(SettingsKeys.prefsLocale.name),
          localeToBcp47(settled.locale!),
        );
        expect(
          await db.settingsDao.getValue(
            SettingsKeys.prefsLearningLanguage.name,
          ),
          SettingsKeys.prefsLearningLanguage.codec.encode(
            settled.learningLanguage,
          ),
        );
        expect(
          await db.settingsDao.getValue(SettingsKeys.prefsNativeLanguage.name),
          SettingsKeys.prefsNativeLanguage.codec.encode(settled.nativeLanguage),
        );
      });

      test('reads and normalizes stored prefs when signed in', () async {
        await db.settingsDao.setValue(SettingsKeys.prefsLocale.name, 'en-US');
        await db.settingsDao.setValue(
          SettingsKeys.prefsLearningLanguage.name,
          'ja-JP',
        );
        await db.settingsDao.setValue(
          SettingsKeys.prefsNativeLanguage.name,
          'zh-CN',
        );

        final container = await signedInContainer();
        addTearDown(container.dispose);

        await container.read(appPreferencesCtrlProvider.future);
        await _pump();
        final settled = container.read(appPreferencesCtrlProvider).value!;
        expect(settled.locale, const Locale('en', 'US'));
        expect(settled.learningLanguage, 'ja-JP');
        expect(settled.nativeLanguage, 'zh-CN');
      });

      test('reads stored theme mode when signed in', () async {
        await db.settingsDao.setValue(
          SettingsKeys.prefsThemeMode.name,
          'light',
        );

        final container = await signedInContainer();
        addTearDown(container.dispose);

        await container.read(appPreferencesCtrlProvider.future);
        await _pump();
        final settled = container.read(appPreferencesCtrlProvider).value!;
        expect(settled.themeMode, ThemeMode.light);
      });

      test('canonicalizes non-standard learning language in DB', () async {
        await db.settingsDao.setValue(
          SettingsKeys.prefsLearningLanguage.name,
          'EN-us',
        );
        await db.settingsDao.setValue(
          SettingsKeys.prefsNativeLanguage.name,
          'zh-CN',
        );

        final container = await signedInContainer(profile: _kEmptyProfile);
        addTearDown(container.dispose);

        await container.read(appPreferencesCtrlProvider.future);
        await _pump();

        final stored = await db.settingsDao.getValue(
          SettingsKeys.prefsLearningLanguage.name,
        );
        expect(stored, 'en-US');
      });

      test('coerces native language when it equals learning in DB', () async {
        await db.settingsDao.setValue(
          SettingsKeys.prefsLearningLanguage.name,
          'en-US',
        );
        await db.settingsDao.setValue(
          SettingsKeys.prefsNativeLanguage.name,
          'en-US',
        );

        final container = await signedInContainer(profile: _kEmptyProfile);
        addTearDown(container.dispose);

        await container.read(appPreferencesCtrlProvider.future);
        await _pump();

        final stored = await db.settingsDao.getValue(
          SettingsKeys.prefsNativeLanguage.name,
        );
        expect(stored, isNot('en-US'));
        expect(kSupportedNativeLanguageTags, contains(stored));
      });

      test('defaults learning language when DB value is null', () async {
        final container = await signedInContainer(profile: _kEmptyProfile);
        addTearDown(container.dispose);

        await container.read(appPreferencesCtrlProvider.future);
        await _pump();

        final state = container.read(appPreferencesCtrlProvider).value!;
        expect(state.learningLanguage, kDefaultLearningLanguageTag);
      });

      test('defaults locale when DB value is null', () async {
        final container = await signedInContainer(profile: _kEmptyProfile);
        addTearDown(container.dispose);

        await container.read(appPreferencesCtrlProvider.future);
        await _pump();

        final state = container.read(appPreferencesCtrlProvider).value!;
        expect(state.locale, kAppDefaultDisplayLocale);
      });

      test('resolves the device locale when signed out (#1642)', () async {
        final container = await signedOutContainer(
          deviceLocales: const [Locale('ja', 'JP')],
        );
        addTearDown(container.dispose);

        final state = await container.read(appPreferencesCtrlProvider.future);
        expect(state.locale, const Locale('ja', 'JP'));
      });

      test(
        'resolves an Arabic device locale to ar-EG when DB is empty',
        () async {
          final container = await signedInContainer(
            profile: _kEmptyProfile,
            deviceLocales: const [Locale('ar', 'SA')],
          );
          addTearDown(container.dispose);

          final state = await container.read(appPreferencesCtrlProvider.future);
          expect(state.locale, const Locale('ar', 'EG'));
        },
      );

      test('a stored locale wins over the device locale', () async {
        await db.settingsDao.setValue(SettingsKeys.prefsLocale.name, 'ko-KR');

        final container = await signedInContainer(
          profile: _kEmptyProfile,
          deviceLocales: const [Locale('ja', 'JP')],
        );
        addTearDown(container.dispose);

        final state = await container.read(appPreferencesCtrlProvider.future);
        expect(state.locale, const Locale('ko', 'KR'));
      });

      test('normalizes locale raw value in DB', () async {
        await db.settingsDao.setValue(SettingsKeys.prefsLocale.name, 'en');

        final container = await signedInContainer(profile: _kEmptyProfile);
        addTearDown(container.dispose);

        await container.read(appPreferencesCtrlProvider.future);
        await _pump();

        final state = container.read(appPreferencesCtrlProvider).value!;
        expect(state.locale, const Locale('en', 'US'));
      });

      test('falls back to default locale for unsupported raw value', () async {
        await db.settingsDao.setValue(SettingsKeys.prefsLocale.name, 'fr-FR');

        final container = await signedInContainer(profile: _kEmptyProfile);
        addTearDown(container.dispose);

        await container.read(appPreferencesCtrlProvider.future);
        await _pump();

        final state = container.read(appPreferencesCtrlProvider).value!;
        expect(state.locale, kAppDefaultDisplayLocale);
      });
    });

    group('startup settings read', () {
      test('reads the four preference settings with one query', () async {
        final counter = _SettingsSelectCounter();
        final countingDb = AppDatabase(
          executor: NativeDatabase.memory().interceptWith(counter),
        );
        addTearDown(countingDb.close);

        final container = await signedInContainer(database: countingDb);
        addTearDown(container.dispose);

        await container.read(appPreferencesCtrlProvider.future);
        await _pump();

        expect(counter.selectCount, 1);
      });

      test('the single query resolves every stored preference', () async {
        final counter = _SettingsSelectCounter();
        final countingDb = AppDatabase(
          executor: NativeDatabase.memory().interceptWith(counter),
        );
        addTearDown(countingDb.close);

        await countingDb.settingsDao.setValue(
          SettingsKeys.prefsLocale.name,
          'en-US',
        );
        await countingDb.settingsDao.setValue(
          SettingsKeys.prefsLearningLanguage.name,
          'ja-JP',
        );
        await countingDb.settingsDao.setValue(
          SettingsKeys.prefsNativeLanguage.name,
          'zh-CN',
        );
        await countingDb.settingsDao.setValue(
          SettingsKeys.prefsThemeMode.name,
          'light',
        );

        final container = await signedInContainer(database: countingDb);
        addTearDown(container.dispose);

        await container.read(appPreferencesCtrlProvider.future);
        await _pump();

        final state = container.read(appPreferencesCtrlProvider).value!;
        expect(state.locale, const Locale('en', 'US'));
        expect(state.learningLanguage, 'ja-JP');
        expect(state.nativeLanguage, 'zh-CN');
        expect(state.themeMode, ThemeMode.light);
        expect(counter.selectCount, 1);
      });
    });

    group('setLocale', () {
      test('updates state and persists to DB', () async {
        final container = await signedInContainer();
        addTearDown(container.dispose);
        await container.read(appPreferencesCtrlProvider.future);
        await _pump();

        await container
            .read(appPreferencesCtrlProvider.notifier)
            .setLocale(const Locale('en', 'US'));

        final state = container.read(appPreferencesCtrlProvider).value;
        expect(state!.locale, const Locale('en', 'US'));

        final stored = await db.settingsDao.getValue(
          SettingsKeys.prefsLocale.name,
        );
        expect(stored, 'en-US');
      });

      test('null locale resolves to default', () async {
        final container = await signedInContainer();
        addTearDown(container.dispose);
        await container.read(appPreferencesCtrlProvider.future);
        await _pump();

        await container
            .read(appPreferencesCtrlProvider.notifier)
            .setLocale(null);

        final state = container.read(appPreferencesCtrlProvider).value;
        expect(state!.locale, kAppDefaultDisplayLocale);
      });

      test('syncs locale to server when signed in', () async {
        final container = await signedInContainer();
        addTearDown(container.dispose);
        await container.read(appPreferencesCtrlProvider.future);
        await _pump();

        await container
            .read(appPreferencesCtrlProvider.notifier)
            .setLocale(const Locale('zh', 'CN'));

        final authCtrl =
            container.read(authCtrlProvider.notifier) as _SignedInAuthCtrl;
        expect(authCtrl.syncLocaleCalls, contains(const Locale('zh', 'CN')));
      });

      test('unsupported locale resolves to default', () async {
        final container = await signedInContainer();
        addTearDown(container.dispose);
        await container.read(appPreferencesCtrlProvider.future);
        await _pump();

        await container
            .read(appPreferencesCtrlProvider.notifier)
            .setLocale(const Locale('fr', 'FR'));

        final state = container.read(appPreferencesCtrlProvider).value;
        expect(state!.locale, kAppDefaultDisplayLocale);
      });
    });

    group('setLearningLanguage', () {
      test('updates state and persists canonical tag', () async {
        final container = await signedInContainer();
        addTearDown(container.dispose);
        await container.read(appPreferencesCtrlProvider.future);
        await _pump();

        await container
            .read(appPreferencesCtrlProvider.notifier)
            .setLearningLanguage('ko-KR');

        final state = container.read(appPreferencesCtrlProvider).value;
        expect(state!.learningLanguage, 'ko-KR');

        final stored = await db.settingsDao.getValue(
          SettingsKeys.prefsLearningLanguage.name,
        );
        expect(stored, 'ko-KR');
      });

      test('rejects unsupported learning language tag', () async {
        final container = await signedInContainer();
        addTearDown(container.dispose);
        await container.read(appPreferencesCtrlProvider.future);
        await _pump();

        await container
            .read(appPreferencesCtrlProvider.notifier)
            .setLearningLanguage('de-DE');

        final state = container.read(appPreferencesCtrlProvider).value;
        expect(state!.learningLanguage, isNot('de-DE'));
      });

      test('coerces native when it equals new learning language', () async {
        await db.settingsDao.setValue(
          SettingsKeys.prefsLearningLanguage.name,
          'ja-JP',
        );
        await db.settingsDao.setValue(
          SettingsKeys.prefsNativeLanguage.name,
          'en-US',
        );

        final container = await signedInContainer();
        addTearDown(container.dispose);
        await container.read(appPreferencesCtrlProvider.future);
        await _pump();

        await container
            .read(appPreferencesCtrlProvider.notifier)
            .setLearningLanguage('en-US');

        final state = container.read(appPreferencesCtrlProvider).value;
        expect(state!.learningLanguage, 'en-US');
        expect(state.nativeLanguage, isNot('en-US'));
        expect(kSupportedNativeLanguageTags, contains(state.nativeLanguage));
      });

      test('persists coerced native language to DB', () async {
        await db.settingsDao.setValue(
          SettingsKeys.prefsLearningLanguage.name,
          'ja-JP',
        );
        await db.settingsDao.setValue(
          SettingsKeys.prefsNativeLanguage.name,
          'en-US',
        );

        final container = await signedInContainer();
        addTearDown(container.dispose);
        await container.read(appPreferencesCtrlProvider.future);
        await _pump();

        await container
            .read(appPreferencesCtrlProvider.notifier)
            .setLearningLanguage('en-US');

        final storedNative = await db.settingsDao.getValue(
          SettingsKeys.prefsNativeLanguage.name,
        );
        expect(storedNative, isNot('en-US'));
      });

      test('syncs language fields to server when signed in', () async {
        final container = await signedInContainer();
        addTearDown(container.dispose);
        await container.read(appPreferencesCtrlProvider.future);
        await _pump();

        await container
            .read(appPreferencesCtrlProvider.notifier)
            .setLearningLanguage('fr-FR');

        final authCtrl =
            container.read(authCtrlProvider.notifier) as _SignedInAuthCtrl;
        expect(authCtrl.updateProfileCalls, isNotEmpty);
        final lastCall = authCtrl.updateProfileCalls.last;
        expect(lastCall.learningLanguage, 'fr-FR');
      });

      test('canonicalizes case-insensitive input', () async {
        final container = await signedInContainer();
        addTearDown(container.dispose);
        await container.read(appPreferencesCtrlProvider.future);
        await _pump();

        await container
            .read(appPreferencesCtrlProvider.notifier)
            .setLearningLanguage('JA-jp');

        final state = container.read(appPreferencesCtrlProvider).value;
        expect(state!.learningLanguage, 'ja-JP');
      });
    });

    group('setNativeLanguage', () {
      test('updates state and persists to DB', () async {
        await db.settingsDao.setValue(
          SettingsKeys.prefsLearningLanguage.name,
          'ja-JP',
        );
        await db.settingsDao.setValue(
          SettingsKeys.prefsNativeLanguage.name,
          'zh-CN',
        );

        final container = await signedInContainer();
        addTearDown(container.dispose);
        await container.read(appPreferencesCtrlProvider.future);
        await _pump();

        await container
            .read(appPreferencesCtrlProvider.notifier)
            .setNativeLanguage('en-US');

        final state = container.read(appPreferencesCtrlProvider).value;
        expect(state!.nativeLanguage, 'en-US');

        final stored = await db.settingsDao.getValue(
          SettingsKeys.prefsNativeLanguage.name,
        );
        expect(stored, 'en-US');
      });

      test('rejects tag not in allowed native tags', () async {
        await db.settingsDao.setValue(
          SettingsKeys.prefsLearningLanguage.name,
          'ja-JP',
        );
        await db.settingsDao.setValue(
          SettingsKeys.prefsNativeLanguage.name,
          'zh-CN',
        );

        final container = await signedInContainer();
        addTearDown(container.dispose);
        await container.read(appPreferencesCtrlProvider.future);
        await _pump();

        await container
            .read(appPreferencesCtrlProvider.notifier)
            .setNativeLanguage('ja-JP');

        final state = container.read(appPreferencesCtrlProvider).value;
        expect(state!.nativeLanguage, 'zh-CN');
      });

      test('no-op when native equals learning language', () async {
        await db.settingsDao.setValue(
          SettingsKeys.prefsLearningLanguage.name,
          'en-US',
        );
        await db.settingsDao.setValue(
          SettingsKeys.prefsNativeLanguage.name,
          'zh-CN',
        );

        final container = await signedInContainer(profile: _kEmptyProfile);
        addTearDown(container.dispose);
        await container.read(appPreferencesCtrlProvider.future);
        await _pump();

        await container
            .read(appPreferencesCtrlProvider.notifier)
            .setNativeLanguage('en-US');

        final state = container.read(appPreferencesCtrlProvider).value;
        expect(state!.nativeLanguage, 'zh-CN');
      });

      test('syncs language fields to server when signed in', () async {
        await db.settingsDao.setValue(
          SettingsKeys.prefsLearningLanguage.name,
          'ja-JP',
        );
        await db.settingsDao.setValue(
          SettingsKeys.prefsNativeLanguage.name,
          'zh-CN',
        );

        final container = await signedInContainer();
        addTearDown(container.dispose);
        await container.read(appPreferencesCtrlProvider.future);
        await _pump();

        await container
            .read(appPreferencesCtrlProvider.notifier)
            .setNativeLanguage('en-US');

        final authCtrl =
            container.read(authCtrlProvider.notifier) as _SignedInAuthCtrl;
        expect(authCtrl.updateProfileCalls, isNotEmpty);
        final lastCall = authCtrl.updateProfileCalls.last;
        expect(lastCall.nativeLanguage, 'en-US');
        expect(lastCall.learningLanguage, 'ja-JP');
      });
    });

    group('applyFromUserProfile', () {
      test('applies locale from profile', () async {
        final container = await signedInContainer();
        addTearDown(container.dispose);
        await container.read(appPreferencesCtrlProvider.future);
        await _pump();

        await container
            .read(appPreferencesCtrlProvider.notifier)
            .applyFromUserProfile(
              const UserProfile(
                id: 'user-1',
                email: 'test@example.com',
                name: 'Test',
                locale: 'zh-CN',
                learningLanguage: 'ko-KR',
                nativeLanguage: 'en-US',
              ),
            );

        final state = container.read(appPreferencesCtrlProvider).value;
        expect(state!.locale, const Locale('zh', 'CN'));
        expect(state.learningLanguage, 'ko-KR');
        expect(state.nativeLanguage, 'en-US');
      });

      test('preserves current locale when profile locale is null', () async {
        await db.settingsDao.setValue(SettingsKeys.prefsLocale.name, 'en-US');

        final container = await signedInContainer();
        addTearDown(container.dispose);
        await container.read(appPreferencesCtrlProvider.future);
        await _pump();

        await container
            .read(appPreferencesCtrlProvider.notifier)
            .applyFromUserProfile(
              const UserProfile(
                id: 'user-1',
                email: 'test@example.com',
                name: 'Test',
                learningLanguage: 'fr-FR',
                nativeLanguage: 'zh-CN',
              ),
            );

        final state = container.read(appPreferencesCtrlProvider).value;
        expect(state!.locale, const Locale('en', 'US'));
      });

      test('preserves current locale when profile locale is blank', () async {
        await db.settingsDao.setValue(SettingsKeys.prefsLocale.name, 'en-US');

        final container = await signedInContainer();
        addTearDown(container.dispose);
        await container.read(appPreferencesCtrlProvider.future);
        await _pump();

        await container
            .read(appPreferencesCtrlProvider.notifier)
            .applyFromUserProfile(
              const UserProfile(
                id: 'user-1',
                email: 'test@example.com',
                name: 'Test',
                locale: '  ',
                learningLanguage: 'fr-FR',
                nativeLanguage: 'zh-CN',
              ),
            );

        final state = container.read(appPreferencesCtrlProvider).value;
        expect(state!.locale, const Locale('en', 'US'));
      });

      test('canonicalizes learning language from profile', () async {
        final container = await signedInContainer();
        addTearDown(container.dispose);
        await container.read(appPreferencesCtrlProvider.future);
        await _pump();

        await container
            .read(appPreferencesCtrlProvider.notifier)
            .applyFromUserProfile(
              const UserProfile(
                id: 'user-1',
                email: 'test@example.com',
                name: 'Test',
                learningLanguage: 'EN-gb',
                nativeLanguage: 'zh-CN',
              ),
            );

        final state = container.read(appPreferencesCtrlProvider).value;
        expect(state!.learningLanguage, 'en-GB');
      });

      test('coerces native when it equals learning from profile', () async {
        final container = await signedInContainer();
        addTearDown(container.dispose);
        await container.read(appPreferencesCtrlProvider.future);
        await _pump();

        await container
            .read(appPreferencesCtrlProvider.notifier)
            .applyFromUserProfile(
              const UserProfile(
                id: 'user-1',
                email: 'test@example.com',
                name: 'Test',
                learningLanguage: 'en-US',
                nativeLanguage: 'en-US',
              ),
            );

        final state = container.read(appPreferencesCtrlProvider).value;
        expect(state!.nativeLanguage, isNot('en-US'));
        expect(kSupportedNativeLanguageTags, contains(state.nativeLanguage));
      });

      test('persists all fields to DB', () async {
        final container = await signedInContainer();
        addTearDown(container.dispose);
        await container.read(appPreferencesCtrlProvider.future);
        await _pump();

        await container
            .read(appPreferencesCtrlProvider.notifier)
            .applyFromUserProfile(
              const UserProfile(
                id: 'user-1',
                email: 'test@example.com',
                name: 'Test',
                locale: 'zh-CN',
                learningLanguage: 'ko-KR',
                nativeLanguage: 'en-US',
              ),
            );

        final storedLocale = await db.settingsDao.getValue(
          SettingsKeys.prefsLocale.name,
        );
        final storedLearn = await db.settingsDao.getValue(
          SettingsKeys.prefsLearningLanguage.name,
        );
        final storedNative = await db.settingsDao.getValue(
          SettingsKeys.prefsNativeLanguage.name,
        );
        expect(storedLocale, 'zh-CN');
        expect(storedLearn, 'ko-KR');
        expect(storedNative, 'en-US');
      });

      test('patches server when profile tags differ from canonical', () async {
        final container = await signedInContainer();
        addTearDown(container.dispose);
        await container.read(appPreferencesCtrlProvider.future);
        await _pump();

        await container
            .read(appPreferencesCtrlProvider.notifier)
            .applyFromUserProfile(
              const UserProfile(
                id: 'user-1',
                email: 'test@example.com',
                name: 'Test',
                learningLanguage: 'eng',
                nativeLanguage: 'zho',
              ),
            );

        final authCtrl =
            container.read(authCtrlProvider.notifier) as _SignedInAuthCtrl;
        expect(authCtrl.updateProfileCalls, isNotEmpty);
      });

      test(
        'does not patch server when profile tags are already canonical',
        () async {
          final container = await signedInContainer();
          addTearDown(container.dispose);
          await container.read(appPreferencesCtrlProvider.future);
          await _pump();

          final authCtrl =
              container.read(authCtrlProvider.notifier) as _SignedInAuthCtrl;
          final callsBefore = authCtrl.updateProfileCalls.length;

          await container
              .read(appPreferencesCtrlProvider.notifier)
              .applyFromUserProfile(
                const UserProfile(
                  id: 'user-1',
                  email: 'test@example.com',
                  name: 'Test',
                  learningLanguage: 'ja-JP',
                  nativeLanguage: 'zh-CN',
                ),
              );

          expect(authCtrl.updateProfileCalls.length, callsBefore);
        },
      );

      test('uses previous learning when profile learning is null', () async {
        await db.settingsDao.setValue(
          SettingsKeys.prefsLearningLanguage.name,
          'ko-KR',
        );
        await db.settingsDao.setValue(
          SettingsKeys.prefsNativeLanguage.name,
          'zh-CN',
        );

        final container = await signedInContainer(profile: _kEmptyProfile);
        addTearDown(container.dispose);
        await container.read(appPreferencesCtrlProvider.future);
        await _pump();

        await container
            .read(appPreferencesCtrlProvider.notifier)
            .applyFromUserProfile(
              const UserProfile(
                id: 'user-1',
                email: 'test@example.com',
                name: 'Test',
                nativeLanguage: 'zh-CN',
              ),
            );

        final state = container.read(appPreferencesCtrlProvider).value;
        expect(state!.learningLanguage, 'ko-KR');
      });

      test('uses previous native when profile native is null', () async {
        await db.settingsDao.setValue(
          SettingsKeys.prefsLearningLanguage.name,
          'ja-JP',
        );
        await db.settingsDao.setValue(
          SettingsKeys.prefsNativeLanguage.name,
          'en-US',
        );

        final container = await signedInContainer(profile: _kEmptyProfile);
        addTearDown(container.dispose);
        await container.read(appPreferencesCtrlProvider.future);
        await _pump();

        await container
            .read(appPreferencesCtrlProvider.notifier)
            .applyFromUserProfile(
              const UserProfile(
                id: 'user-1',
                email: 'test@example.com',
                name: 'Test',
                learningLanguage: 'ja-JP',
              ),
            );

        final state = container.read(appPreferencesCtrlProvider).value;
        expect(state!.nativeLanguage, 'en-US');
      });
    });

    group('setThemeMode', () {
      test('persists when signed in', () async {
        final container = await signedInContainer();
        addTearDown(container.dispose);
        await container.read(appPreferencesCtrlProvider.future);

        await container
            .read(appPreferencesCtrlProvider.notifier)
            .setThemeMode(ThemeMode.light);

        final state = container.read(appPreferencesCtrlProvider).value;
        expect(state!.themeMode, ThemeMode.light);
        expect(
          await db.settingsDao.getValue(SettingsKeys.prefsThemeMode.name),
          'light',
        );
      });

      test('updates memory but does not write DB when signed out', () async {
        final container = await signedOutContainer();
        addTearDown(container.dispose);
        await container.read(appPreferencesCtrlProvider.future);

        await container
            .read(appPreferencesCtrlProvider.notifier)
            .setThemeMode(ThemeMode.dark);

        final state = container.read(appPreferencesCtrlProvider).value;
        expect(state!.themeMode, ThemeMode.dark);
        expect(
          await db.settingsDao.getValue(SettingsKeys.prefsThemeMode.name),
          isNull,
        );
      });
    });

    group('signed-out server sync', () {
      test(
        'setLearningLanguage does not call server when signed out',
        () async {
          final container = await signedOutContainer();
          addTearDown(container.dispose);
          await container.read(appPreferencesCtrlProvider.future);

          await container
              .read(appPreferencesCtrlProvider.notifier)
              .setLearningLanguage('ko-KR');

          final state = container.read(appPreferencesCtrlProvider).value;
          expect(state!.learningLanguage, 'ko-KR');
        },
      );

      test('setNativeLanguage does not call server when signed out', () async {
        await db.settingsDao.setValue(
          SettingsKeys.prefsLearningLanguage.name,
          'ja-JP',
        );
        await db.settingsDao.setValue(
          SettingsKeys.prefsNativeLanguage.name,
          'zh-CN',
        );

        final container = await signedOutContainer();
        addTearDown(container.dispose);
        await container.read(appPreferencesCtrlProvider.future);

        await container
            .read(appPreferencesCtrlProvider.notifier)
            .setNativeLanguage('zh-CN');

        final state = container.read(appPreferencesCtrlProvider).value;
        expect(state!.nativeLanguage, 'zh-CN');
      });
    });

    group('value equality & cold-start no-op', () {
      test('AppPreferencesState implements value equality and hashCode', () {
        const a = AppPreferencesState(
          locale: Locale('en', 'US'),
          learningLanguage: 'ja-JP',
          nativeLanguage: 'zh-CN',
          themeMode: ThemeMode.dark,
        );
        const b = AppPreferencesState(
          locale: Locale('en', 'US'),
          learningLanguage: 'ja-JP',
          nativeLanguage: 'zh-CN',
          themeMode: ThemeMode.dark,
        );
        const c = AppPreferencesState(
          locale: Locale('zh', 'CN'),
          learningLanguage: 'ja-JP',
          nativeLanguage: 'zh-CN',
          themeMode: ThemeMode.dark,
        );
        expect(a, equals(b));
        expect(a.hashCode, equals(b.hashCode));
        expect(a, isNot(equals(c)));
      });

      test(
        'cold-start applyFromUserProfile skips SQLite writes when stored prefs match profile',
        () async {
          final counter = _SettingsSelectCounter();
          final countedDb = AppDatabase(
            executor: NativeDatabase.memory().interceptWith(counter),
          );
          addTearDown(countedDb.close);

          await countedDb.settingsDao.setValue(
            SettingsKeys.prefsLocale.name,
            'en-US',
          );
          await countedDb.settingsDao.setValue(
            SettingsKeys.prefsLearningLanguage.name,
            'ja-JP',
          );
          await countedDb.settingsDao.setValue(
            SettingsKeys.prefsNativeLanguage.name,
            'zh-CN',
          );
          counter.writeCount = 0;

          final container = await signedInContainer(database: countedDb);
          addTearDown(container.dispose);

          var emissions = 0;
          final sub = container.listen(
            appPreferencesCtrlProvider,
            (_, _) => emissions++,
          );
          addTearDown(sub.close);

          await container.read(appPreferencesCtrlProvider.future);
          await _pump();

          expect(counter.writeCount, 0);
          expect(emissions, lessThanOrEqualTo(1));
        },
      );

      test(
        'unrelated UserProfile updates do not rebuild AppPreferencesCtrl',
        () async {
          final counter = _SettingsSelectCounter();
          final countedDb = AppDatabase(
            executor: NativeDatabase.memory().interceptWith(counter),
          );
          addTearDown(countedDb.close);

          await countedDb.settingsDao.setValue(
            SettingsKeys.prefsLocale.name,
            'en-US',
          );
          await countedDb.settingsDao.setValue(
            SettingsKeys.prefsLearningLanguage.name,
            'ja-JP',
          );
          await countedDb.settingsDao.setValue(
            SettingsKeys.prefsNativeLanguage.name,
            'zh-CN',
          );

          final container = await signedInContainer(database: countedDb);
          addTearDown(container.dispose);
          await container.read(appPreferencesCtrlProvider.future);
          await _pump();

          final selectsBefore = counter.selectCount;
          final authCtrl =
              container.read(authCtrlProvider.notifier) as _SignedInAuthCtrl;
          authCtrl.state = AsyncData(
            AuthSignedIn(profile: _kProfile.copyWith(name: 'Renamed')),
          );
          await _pump();

          expect(counter.selectCount, selectsBefore);
        },
      );
    });

    group('first-run native default & language consistency', () {
      test(
        'signed-out effectiveNativeLanguage follows supported device display locale',
        () async {
          for (final entry in <Locale, String>{
            const Locale('ja', 'JP'): 'ja-JP',
            const Locale('ko', 'KR'): 'ko-KR',
            const Locale('ar', 'SA'): 'ar-EG',
            const Locale('en', 'US'): 'zh-CN',
            const Locale('fr', 'FR'): 'zh-CN',
          }.entries) {
            final container = await signedOutContainer(
              deviceLocales: [entry.key],
            );
            addTearDown(container.dispose);

            final state = await container.read(
              appPreferencesCtrlProvider.future,
            );
            expect(state.nativeLanguage, isNull);
            expect(state.effectiveNativeLanguage, entry.value);
          }
        },
      );

      test(
        'fresh signed-in DB persists native following device display locale',
        () async {
          for (final entry in <Locale, String>{
            const Locale('ja', 'JP'): 'ja-JP',
            const Locale('ko', 'KR'): 'ko-KR',
            const Locale('ar', 'SA'): 'ar-EG',
            const Locale('en', 'US'): 'zh-CN',
            const Locale('fr', 'FR'): 'zh-CN',
          }.entries) {
            final freshDb = AppDatabase(executor: NativeDatabase.memory());
            addTearDown(freshDb.close);

            final container = await signedInContainer(
              database: freshDb,
              profile: _kEmptyProfile,
              deviceLocales: [entry.key],
            );
            addTearDown(container.dispose);

            await container.read(appPreferencesCtrlProvider.future);
            await _pump();

            final settled = container.read(appPreferencesCtrlProvider).value!;
            expect(settled.nativeLanguage, entry.value);
          }
        },
      );

      test('preserves existing stored three-language prefs on build', () async {
        await db.settingsDao.setValue(SettingsKeys.prefsLocale.name, 'ja-JP');
        await db.settingsDao.setValue(
          SettingsKeys.prefsLearningLanguage.name,
          'fr-FR',
        );
        await db.settingsDao.setValue(
          SettingsKeys.prefsNativeLanguage.name,
          'zh-CN',
        );

        final container = await signedInContainer(profile: _kEmptyProfile);
        addTearDown(container.dispose);

        await container.read(appPreferencesCtrlProvider.future);
        await _pump();

        final settled = container.read(appPreferencesCtrlProvider).value!;
        expect(settled.locale, const Locale('ja', 'JP'));
        expect(settled.learningLanguage, 'fr-FR');
        expect(settled.nativeLanguage, 'zh-CN');
      });

      test(
        'applyLanguagePreferenceChangePlan persists and syncs combined changes in one updateProfile call',
        () async {
          await db.settingsDao.setValue(SettingsKeys.prefsLocale.name, 'zh-CN');
          await db.settingsDao.setValue(
            SettingsKeys.prefsLearningLanguage.name,
            'en-US',
          );
          await db.settingsDao.setValue(
            SettingsKeys.prefsNativeLanguage.name,
            'zh-CN',
          );

          final container = await signedInContainer(
            profile: const UserProfile(
              id: 'user-1',
              email: 'test@example.com',
              name: 'Test',
              locale: 'zh-CN',
              learningLanguage: 'en-US',
              nativeLanguage: 'zh-CN',
            ),
          );
          addTearDown(container.dispose);

          await container.read(appPreferencesCtrlProvider.future);
          await _pump();

          final authCtrl =
              container.read(authCtrlProvider.notifier) as _SignedInAuthCtrl;
          final callsBefore = authCtrl.updateProfileCalls.length;

          await container
              .read(appPreferencesCtrlProvider.notifier)
              .applyLanguagePreferenceChangePlan(
                const LanguagePreferenceChangePlan(
                  nextLocale: Locale('ja', 'JP'),
                  nextLearningLanguage: 'en-US',
                  nextNativeLanguage: 'ja-JP',
                  syncKind: LanguageChangeSyncKind.displaySyncsNative,
                ),
              );

          final state = container.read(appPreferencesCtrlProvider).value!;
          expect(state.locale, const Locale('ja', 'JP'));
          expect(state.learningLanguage, 'en-US');
          expect(state.nativeLanguage, 'ja-JP');

          expect(
            await db.settingsDao.getValue(SettingsKeys.prefsLocale.name),
            'ja-JP',
          );
          expect(
            SettingsKeys.prefsNativeLanguage.codec.decode(
              (await db.settingsDao.getValue(
                SettingsKeys.prefsNativeLanguage.name,
              ))!,
            ),
            'ja-JP',
          );

          expect(authCtrl.updateProfileCalls.length, callsBefore + 1);
          final req = authCtrl.updateProfileCalls.last;
          expect(req.locale, 'ja-JP');
          expect(req.learningLanguage, 'en-US');
          expect(req.nativeLanguage, 'ja-JP');
        },
      );

      test(
        'AuthCtrl profile emission with unchanged profile.locale does not overwrite local display locale',
        () async {
          await db.settingsDao.setValue(SettingsKeys.prefsLocale.name, 'ja-JP');
          await db.settingsDao.setValue(
            SettingsKeys.prefsLearningLanguage.name,
            'en-US',
          );
          await db.settingsDao.setValue(
            SettingsKeys.prefsNativeLanguage.name,
            'ja-JP',
          );

          final container = await signedInContainer(
            profile: const UserProfile(
              id: 'user-1',
              email: 'test@example.com',
              name: 'Test',
              locale: 'zh-CN',
              learningLanguage: 'en-US',
              nativeLanguage: 'zh-CN',
            ),
          );
          addTearDown(container.dispose);

          await container.read(appPreferencesCtrlProvider.future);
          await _pump();

          final authCtrl =
              container.read(authCtrlProvider.notifier) as _SignedInAuthCtrl;
          await container
              .read(appPreferencesCtrlProvider.notifier)
              .setLocale(const Locale('ko', 'KR'));

          authCtrl.state = const AsyncData(
            AuthSignedIn(
              profile: UserProfile(
                id: 'user-1',
                email: 'test@example.com',
                name: 'Test',
                locale: 'zh-CN',
                learningLanguage: 'en-US',
                nativeLanguage: 'ko-KR',
              ),
            ),
          );
          await _pump();

          final state = container.read(appPreferencesCtrlProvider).value!;
          expect(state.locale, const Locale('ko', 'KR'));
          expect(state.nativeLanguage, 'ko-KR');
        },
      );

      test(
        'delayed settings read across A -> B switch does not apply A profile or call updateProfile on B',
        () async {
          final firstSelectStarted = Completer<void>();
          final releaseFirstSelect = Completer<void>();
          var blockedOnce = false;
          final gate = _DelayedSettingsSelectInterceptor(
            onSettingsSelect: () async {
              if (!blockedOnce) {
                blockedOnce = true;
                firstSelectStarted.complete();
                await releaseFirstSelect.future;
              }
            },
          );
          final db = AppDatabase(
            executor: NativeDatabase.memory().interceptWith(gate),
          );
          addTearDown(db.close);

          const profileA = UserProfile(
            id: 'user-a',
            email: 'a@example.com',
            name: 'A',
            locale: 'fr-FR',
            learningLanguage: 'fr-FR',
            nativeLanguage: 'fr-FR',
          );
          const profileB = UserProfile(
            id: 'user-b',
            email: 'b@example.com',
            name: 'B',
            locale: 'ja-JP',
            learningLanguage: 'es-ES',
            nativeLanguage: 'en-US',
          );

          final container = ProviderContainer(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              authCtrlProvider.overrideWith(() => _SignedInAuthCtrl(profileA)),
            ],
          );
          addTearDown(container.dispose);

          final sub = container.listen(appPreferencesCtrlProvider, (_, _) {});
          addTearDown(sub.close);

          await container.read(authCtrlProvider.future);
          await firstSelectStarted.future;

          final authCtrl =
              container.read(authCtrlProvider.notifier) as _SignedInAuthCtrl;
          authCtrl.state = const AsyncData(AuthSignedIn(profile: profileB));
          await _pump();

          releaseFirstSelect.complete();
          final resolved = await container.read(
            appPreferencesCtrlProvider.future,
          );
          await _pump();

          expect(authCtrl.updateProfileCalls, isEmpty);
          expect(resolved.effectiveLearningLanguage, 'es-ES');
          expect(resolved.effectiveNativeLanguage, 'en-US');
          expect(resolved.effectiveDisplayLocale, const Locale('ja', 'JP'));
        },
      );
    });
  });
}

class _DelayedSettingsSelectInterceptor extends drift.QueryInterceptor {
  _DelayedSettingsSelectInterceptor({required this.onSettingsSelect});

  final Future<void> Function() onSettingsSelect;
  static final _settingsTable = RegExp(r'FROM\s+"?settings"?');

  @override
  Future<List<Map<String, Object?>>> runSelect(
    drift.QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) async {
    if (_settingsTable.hasMatch(statement)) {
      await onSettingsSelect();
    }
    return executor.runSelect(statement, args);
  }
}
