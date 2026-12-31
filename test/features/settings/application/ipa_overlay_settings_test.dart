import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/data/db/settings_keys.dart';
import 'package:enjoy_player/features/transcript/application/ipa_overlay_settings.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(executor: NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  test('setEnabled round-trips via SettingsDao', () async {
    final container = ProviderContainer(
      overrides: [deviceGlobalAppDatabaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);

    expect(await container.read(ipaOverlaySettingsProvider.future), isFalse);
    await container.read(ipaOverlaySettingsProvider.notifier).setEnabled(true);
    expect(await container.read(ipaOverlaySettingsProvider.future), isTrue);
    expect(
      await db.settingsDao.getValue(SettingsKeys.transcriptIpaOverlay.name),
      'true',
    );

    await container.read(ipaOverlaySettingsProvider.notifier).setEnabled(false);
    expect(
      await db.settingsDao.readSetting(SettingsKeys.transcriptIpaOverlay),
      isFalse,
    );
  });

  test('delayed true is not treated as off after await', () async {
    await db.settingsDao.setValue(
      SettingsKeys.transcriptIpaOverlay.name,
      'true',
    );
    final container = ProviderContainer(
      overrides: [deviceGlobalAppDatabaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);

    final loading = container.read(ipaOverlaySettingsProvider);
    expect(loading.value == false, isFalse);
    expect(await container.read(ipaOverlaySettingsProvider.future), isTrue);
    expect(container.read(ipaOverlaySettingsProvider).value, isTrue);
  });
}
