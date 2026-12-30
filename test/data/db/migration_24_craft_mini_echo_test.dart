import 'dart:io';

import 'package:drift/native.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:flutter_test/flutter_test.dart';

const _miniEchoColumns = [
  'last_assessment_json',
  'last_assessment_variant',
  'last_take_path',
];

Future<List<String>> _craftEntryColumns(AppDatabase db) async {
  final rows = await db
      .customSelect("SELECT name FROM pragma_table_info('craft_entries')")
      .get();
  return rows.map((r) => r.read<String>('name')).toList();
}

void main() {
  group('migration 24 — craft_entries Mini-Echo columns', () {
    test('schemaVersion is at least 24', () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      expect(db.schemaVersion, greaterThanOrEqualTo(24));
    });

    test('fresh installs create the Mini-Echo columns', () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final columns = await _craftEntryColumns(db);
      for (final column in _miniEchoColumns) {
        expect(columns, contains(column), reason: column);
      }
    });

    test('upgrade from v23 adds the Mini-Echo columns', () async {
      final file = File(
        '${Directory.systemTemp.path}/'
        'migration_24_${DateTime.now().microsecondsSinceEpoch}.sqlite',
      );
      addTearDown(() {
        if (file.existsSync()) file.deleteSync();
      });

      final seed = AppDatabase(executor: NativeDatabase(file));
      await seed.customStatement(
        'DROP INDEX IF EXISTS idx_craft_entries_last_take_path',
      );
      for (final column in _miniEchoColumns) {
        await seed.customStatement(
          'ALTER TABLE craft_entries DROP COLUMN $column',
        );
      }
      await seed.customStatement('PRAGMA user_version = 23');
      await seed.close();

      final reopened = AppDatabase(executor: NativeDatabase(file));
      addTearDown(reopened.close);
      final columns = await _craftEntryColumns(reopened);
      for (final column in _miniEchoColumns) {
        expect(columns, contains(column), reason: column);
      }
    });
  });
}
