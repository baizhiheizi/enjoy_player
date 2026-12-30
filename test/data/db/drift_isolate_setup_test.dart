import 'dart:io';

import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/drift_isolate_setup.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

import '../../helpers/temp_dir_cleanup.dart';
import '../../support/test_path_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'native options carry an isolate setup and SQLite pragma setup hook',
    () {
      final token = ServicesBinding.rootIsolateToken;

      final options = driftNativeOptions(token!);

      expect(options.isolateSetup, isNotNull);
      expect(options.setup, isNotNull);
    },
  );

  test('default options resolve a root token once a binding exists', () {
    expect(defaultDriftNativeOptions(), isNotNull);
  });

  test('background messenger setup is safe to call more than once', () {
    final token = ServicesBinding.rootIsolateToken!;

    expect(() => initializeDriftBackgroundIsolate(token), returnsNormally);
    expect(
      () => initializeDriftBackgroundIsolate(token),
      returnsNormally,
      reason: 'drift runs isolateSetup on both the worker and read-pool',
    );
  });

  test(
    'AppDatabase with defaultDriftNativeOptions enables WAL and NORMAL sync',
    () async {
      final original = PathProviderPlatform.instance;
      final root = Directory.systemTemp.createTempSync('drift_wal_setup_');
      PathProviderPlatform.instance = TestPathProvider(root.path);
      final db = AppDatabase(name: 'wal_setup_test');
      addTearDown(() async {
        await db.close();
        PathProviderPlatform.instance = original;
        deleteTempDir(root);
      });

      final journalRow = await db
          .customSelect('PRAGMA journal_mode')
          .getSingle();
      final fkRow = await db.customSelect('PRAGMA foreign_keys').getSingle();
      final syncRow = await db.customSelect('PRAGMA synchronous').getSingle();
      final busyRow = await db.customSelect('PRAGMA busy_timeout').getSingle();
      final tempRow = await db.customSelect('PRAGMA temp_store').getSingle();
      final cacheRow = await db.customSelect('PRAGMA cache_size').getSingle();

      expect(journalRow.read<String>('journal_mode').toLowerCase(), 'wal');
      expect(fkRow.read<int>('foreign_keys'), 1);
      expect(syncRow.read<int>('synchronous'), 1);
      expect(busyRow.read<int>('timeout'), 5000);
      expect(tempRow.read<int>('temp_store'), 2);
      expect(cacheRow.read<int>('cache_size'), -16000);
    },
  );
}
