import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/data/db/settings_keys.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/craft/application/craft_preferences_provider.dart';
import 'package:enjoy_player/features/craft/domain/craft_preferences.dart';

class _SignedInAuthCtrl extends AuthCtrl {
  _SignedInAuthCtrl(this.profile);
  final UserProfile profile;
  @override
  Future<AuthState> build() async => AuthSignedIn(profile: profile);
}

class _SignedOutAuthCtrl extends AuthCtrl {
  @override
  Future<AuthState> build() async => const AuthSignedOut();
}

const _profile = UserProfile(id: 'user-1', email: 'a@b.com', name: 'Tester');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;

  setUp(() {
    db = AppDatabase(executor: NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  Future<String?> storedRaw() =>
      db.settingsDao.getValue(SettingsKeys.craftPreferencesV1.name);

  ProviderContainer container({UserProfile? profile = _profile}) {
    return ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        if (profile == null)
          authCtrlProvider.overrideWith(_SignedOutAuthCtrl.new)
        else
          authCtrlProvider.overrideWith(() => _SignedInAuthCtrl(profile)),
      ],
    );
  }

  group('load', () {
    test('hydrates a persisted blob', () async {
      const persisted = CraftPreferences(
        voices: {'en': 'en-US-GuyNeural'},
        showIpa: false,
      );
      await db.settingsDao.setValue(
        SettingsKeys.craftPreferencesV1.name,
        jsonEncode(persisted.toJson()),
      );

      final c = container();
      addTearDown(c.dispose);
      await c.read(authCtrlProvider.future);
      final prefs = await c.read(craftPreferencesCtrlProvider.notifier).load();

      expect(prefs, persisted);
      expect(c.read(craftPreferencesCtrlProvider), persisted);
    });

    test('returns defaults when nothing is stored', () async {
      final c = container();
      addTearDown(c.dispose);
      await c.read(authCtrlProvider.future);
      final prefs = await c.read(craftPreferencesCtrlProvider.notifier).load();
      expect(prefs, CraftPreferences.defaults);
    });

    test('falls back to defaults on a corrupt blob', () async {
      await db.settingsDao.setValue(
        SettingsKeys.craftPreferencesV1.name,
        'not json at all',
      );
      final c = container();
      addTearDown(c.dispose);
      await c.read(authCtrlProvider.future);
      final prefs = await c.read(craftPreferencesCtrlProvider.notifier).load();
      expect(prefs, CraftPreferences.defaults);
    });

    test('is single-flight', () async {
      final c = container();
      addTearDown(c.dispose);
      await c.read(authCtrlProvider.future);
      final notifier = c.read(craftPreferencesCtrlProvider.notifier);
      expect(identical(notifier.load(), notifier.load()), isTrue);
      await notifier.load();
    });

    test('returns defaults without touching the DB when signed out', () async {
      final c = container(profile: null);
      addTearDown(c.dispose);
      await c.read(authCtrlProvider.future);
      final prefs = await c.read(craftPreferencesCtrlProvider.notifier).load();
      expect(prefs, CraftPreferences.defaults);
      expect(await storedRaw(), isNull);
    });
  });

  group('setters', () {
    test('setVoice persists per base language; null removes', () async {
      final c = container();
      addTearDown(c.dispose);
      await c.read(authCtrlProvider.future);
      final notifier = c.read(craftPreferencesCtrlProvider.notifier);
      await notifier.setVoice('en', 'en-US-GuyNeural');
      await notifier.setVoice('JA', 'ja-JP-NanamiNeural');
      expect(c.read(craftPreferencesCtrlProvider).voices, {
        'en': 'en-US-GuyNeural',
        'ja': 'ja-JP-NanamiNeural',
      });

      await notifier.setVoice('en', null);
      final prefs = c.read(craftPreferencesCtrlProvider);
      expect(prefs.voices, {'ja': 'ja-JP-NanamiNeural'});
      expect(
        CraftPreferences.fromJson(
          jsonDecode((await storedRaw())!) as Map<String, dynamic>,
        ).voices,
        {'ja': 'ja-JP-NanamiNeural'},
      );
    });

    test('setters update state but write nothing when signed out', () async {
      final c = container(profile: null);
      addTearDown(c.dispose);
      await c.read(authCtrlProvider.future);
      final notifier = c.read(craftPreferencesCtrlProvider.notifier);
      await notifier.setVoice('en', 'en-US-GuyNeural');
      await notifier.setShowIpa(false);
      expect(c.read(craftPreferencesCtrlProvider).voices, {
        'en': 'en-US-GuyNeural',
      });
      expect(c.read(craftPreferencesCtrlProvider).showIpa, isFalse);
      expect(await storedRaw(), isNull);
    });
  });
}
