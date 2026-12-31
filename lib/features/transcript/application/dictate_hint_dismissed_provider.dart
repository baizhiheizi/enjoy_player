/// Device-persisted dismissal state for the floating Dictate hint pill.
library;

import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/data/db/settings_keys.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final dictateHintDismissedProvider =
    AsyncNotifierProvider<DictateHintDismissedNotifier, bool>(
      DictateHintDismissedNotifier.new,
    );

class DictateHintDismissedNotifier extends AsyncNotifier<bool> {
  @override
  Future<bool> build() async {
    final db = ref.watch(deviceGlobalAppDatabaseProvider);
    return db.settingsDao.readSetting(
      SettingsKeys.transcriptDictateHintDismissed,
    );
  }

  Future<void> dismiss() async {
    if (state.value == true) return;
    state = const AsyncData(true);
    final db = ref.read(deviceGlobalAppDatabaseProvider);
    await db.settingsDao.writeSetting(
      SettingsKeys.transcriptDictateHintDismissed,
      true,
    );
  }
}
