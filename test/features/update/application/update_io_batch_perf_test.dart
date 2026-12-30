@Tags(['perf'])
library;

import 'dart:io';

import 'package:drift/native.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/data/db/settings_keys.dart';
import 'package:enjoy_player/features/update/application/update_controller.dart';
import 'package:enjoy_player/features/update/domain/update_types.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/temp_dir_cleanup.dart';

AppRelease _release() => const AppRelease(
  manifest: ReleaseManifest(
    version: '2.0.0',
    build: 200,
    minSupportedVersion: '1.0.0',
    notes: '',
    assets: {},
  ),
  severity: UpdateSeverity.optional,
  currentVersion: '1.9.0',
);

void main() {
  test(
    'snoozeOptionalUpdate persists both snooze settings atomically via writeSettings',
    () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);

      final container = ProviderContainer(
        overrides: [deviceGlobalAppDatabaseProvider.overrideWithValue(db)],
      );
      addTearDown(container.dispose);

      final release = _release();
      await container
          .read(updateCtrlProvider.notifier)
          .snoozeOptionalUpdate(release);

      final values = await Future.wait([
        db.settingsDao.getValue(SettingsKeys.updateSnoozeUntil.name),
        db.settingsDao.getValue(SettingsKeys.updateSnoozeVersion.name),
      ]);
      expect(values[0], isNotNull);
      expect(values[1], '2.0.0');
    },
  );

  test(
    'snooze settings batched write vs sequential writes A/B microbenchmark (100 batches)',
    skip: 'Local-only microbenchmark; run with --run-skipped.',
    () async {
      final mode = Platform.environment['UPDATE_IO_BENCH_MODE'] ?? 'batched';
      final tempDir = Directory.systemTemp.createTempSync('update_io_bench_');
      final dbFile = File('${tempDir.path}/bench.sqlite');
      final db = AppDatabase(executor: NativeDatabase(dbFile));
      addTearDown(() async {
        await db.close();
        deleteTempDir(tempDir);
      });

      final container = ProviderContainer(
        overrides: [deviceGlobalAppDatabaseProvider.overrideWithValue(db)],
      );
      addTearDown(container.dispose);

      final release = _release();
      const iterations = 100;
      final ctrl = container.read(updateCtrlProvider.notifier);
      final sw = Stopwatch()..start();

      if (mode == 'sequential') {
        for (var i = 0; i < iterations; i++) {
          await db.settingsDao.setValue(
            SettingsKeys.updateSnoozeUntil.name,
            DateTime.now().toUtc().toIso8601String(),
          );
          await db.settingsDao.setValue(
            SettingsKeys.updateSnoozeVersion.name,
            release.manifest.version,
          );
          ctrl.state = UpdateCheckResult(
            availability: UpdateAvailability.upToDate,
            release: release,
          );
        }
      } else {
        for (var i = 0; i < iterations; i++) {
          await ctrl.snoozeOptionalUpdate(release);
        }
      }
      sw.stop();

      // ignore: avoid_print
      print(
        'UPDATE_IO_BENCH[$mode]: ${sw.elapsedMicroseconds} us for $iterations updates '
        '(${(sw.elapsedMicroseconds / iterations).toStringAsFixed(1)} us/op)',
      );
    },
  );
}
