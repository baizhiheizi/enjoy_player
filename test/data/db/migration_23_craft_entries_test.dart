import 'dart:io';

import 'package:drift/native.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('migration 23 — craft_entries', () {
    test('schemaVersion is at least 23', () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      expect(db.schemaVersion, greaterThanOrEqualTo(23));
    });

    test('fresh installs create craft_entries and active indexes', () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final indexes = await db
          .customSelect(
            "SELECT name FROM sqlite_master WHERE type = 'index' "
            "AND name IN ('idx_craft_entries_created_at', "
            "'idx_craft_entries_updated_at', 'idx_craft_entries_deleted_created') "
            'ORDER BY name',
          )
          .get();
      expect(indexes.map((r) => r.read<String>('name')).toList(), [
        'idx_craft_entries_created_at',
        'idx_craft_entries_deleted_created',
        'idx_craft_entries_updated_at',
      ]);
    });

    test('upgrade from v22 creates craft_entries and active indexes', () async {
      final file = File(
        '${Directory.systemTemp.path}/'
        'migration_23_${DateTime.now().microsecondsSinceEpoch}.sqlite',
      );
      addTearDown(() {
        if (file.existsSync()) file.deleteSync();
      });

      final seed = AppDatabase(executor: NativeDatabase(file));
      await seed.customStatement('DROP TABLE IF EXISTS craft_entries');
      await seed.customStatement('PRAGMA user_version = 22');
      await seed.close();

      final reopened = AppDatabase(executor: NativeDatabase(file));
      addTearDown(reopened.close);
      await reopened.customSelect('SELECT 1').get();

      final tables = await reopened
          .customSelect(
            "SELECT name FROM sqlite_master WHERE type = 'table' "
            "AND name = 'craft_entries'",
          )
          .get();
      expect(tables.length, 1);

      final indexes = await reopened
          .customSelect(
            "SELECT name FROM sqlite_master WHERE type = 'index' "
            "AND name IN ('idx_craft_entries_created_at', "
            "'idx_craft_entries_updated_at', 'idx_craft_entries_deleted_created') "
            'ORDER BY name',
          )
          .get();
      expect(indexes.length, 3);
    });
  });
}
