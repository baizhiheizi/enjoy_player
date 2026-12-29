import 'dart:io';

import 'package:drift/native.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:flutter_test/flutter_test.dart';

const _draftReviewColumns = [
  'raw_source_text',
  'context_note',
  're_rewrite_waiver_available',
];

Future<List<String>> _craftEntryColumns(AppDatabase db) async {
  final rows = await db
      .customSelect("SELECT name FROM pragma_table_info('craft_entries')")
      .get();
  return rows.map((r) => r.read<String>('name')).toList();
}

void main() {
  group('migration 26 — craft_entries draft review columns', () {
    test('schemaVersion is at least 26', () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      expect(db.schemaVersion, greaterThanOrEqualTo(26));
    });

    test('fresh installs create the draft review columns', () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final columns = await _craftEntryColumns(db);
      for (final column in _draftReviewColumns) {
        expect(columns, contains(column), reason: column);
      }
    });

    test('upgrade from v25 adds the draft review columns', () async {
      final file = File(
        '${Directory.systemTemp.path}/'
        'migration_26_${DateTime.now().microsecondsSinceEpoch}.sqlite',
      );
      addTearDown(() {
        if (file.existsSync()) file.deleteSync();
      });

      final seed = AppDatabase(executor: NativeDatabase(file));
      for (final column in _draftReviewColumns) {
        await seed.customStatement(
          'ALTER TABLE craft_entries DROP COLUMN $column',
        );
      }
      await seed.customStatement('PRAGMA user_version = 25');
      await seed.close();

      final reopened = AppDatabase(executor: NativeDatabase(file));
      addTearDown(reopened.close);
      final columns = await _craftEntryColumns(reopened);
      for (final column in _draftReviewColumns) {
        expect(columns, contains(column), reason: column);
      }
    });
  });
}
