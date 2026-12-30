import 'dart:io';

import 'package:drift/drift.dart' show Variable;
import 'package:drift/native.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:flutter_test/flutter_test.dart';

const _descIndexes = <String>[
  'idx_ai_cache_kind_updated_at',
  'idx_videos_updated_at',
  'idx_audios_updated_at',
  'idx_echo_sessions_last_active',
  'idx_youtube_feed_entries_published',
];

const _droppedIndexes = <String>[
  'idx_craft_entries_deleted_at',
  'idx_vocabulary_items_next_review_at',
  'idx_recordings_target',
  'idx_dictations_target',
];

const _newIndexes = <String>[
  'idx_recordings_score_created',
  'idx_vocabulary_contexts_created_at',
  'idx_craft_entries_last_take_path',
];

String _normalizeSql(String sql) =>
    sql.replaceAll(RegExp(r'\s+'), ' ').trim().toLowerCase();

Future<Map<String, String>> _schemaMap(AppDatabase db) async {
  final rows = await db
      .customSelect(
        'SELECT type, name, sql FROM sqlite_master '
        "WHERE sql IS NOT NULL AND name NOT LIKE 'sqlite_%' "
        'ORDER BY type, name',
      )
      .get();
  return {
    for (final row in rows)
      '${row.read<String>('type')}:${row.read<String>('name')}': _normalizeSql(
        row.read<String>('sql'),
      ),
  };
}

void main() {
  group(
    'migration 27 — index parity, drops, additions, and close optimize',
    () {
      test('schemaVersion is 27', () async {
        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        expect(db.schemaVersion, 27);
      });

      test(
        'fresh DB has DESC indexes, omits redundant ones, and adds new indexes',
        () async {
          final db = AppDatabase(executor: NativeDatabase.memory());
          addTearDown(db.close);

          final schema = await _schemaMap(db);
          for (final name in _descIndexes) {
            final sql = schema['index:$name'];
            expect(sql, isNotNull, reason: 'missing $name');
            expect(sql, contains('desc'), reason: '$name must be DESC');
          }
          for (final name in _droppedIndexes) {
            expect(schema.containsKey('index:$name'), isFalse, reason: name);
          }
          for (final name in _newIndexes) {
            expect(schema.containsKey('index:$name'), isTrue, reason: name);
          }
          expect(
            schema['index:idx_craft_entries_last_take_path'],
            contains('where last_take_path is not null'),
          );

          final scoredPlan = await db
              .customSelect(
                'EXPLAIN QUERY PLAN '
                'SELECT * FROM recordings '
                'WHERE pronunciation_score IS NOT NULL '
                'ORDER BY pronunciation_score ASC, created_at DESC LIMIT 50',
              )
              .get();
          expect(
            scoredPlan.map((r) => r.read<String>('detail')).join('\n'),
            contains('idx_recordings_score_created'),
          );

          final takePlan = await db
              .customSelect(
                'EXPLAIN QUERY PLAN '
                'SELECT last_take_path FROM craft_entries '
                'WHERE last_take_path IS NOT NULL',
                variables: const <Variable<Object>>[],
              )
              .get();
          expect(
            takePlan.map((r) => r.read<String>('detail')).join('\n'),
            contains('idx_craft_entries_last_take_path'),
          );
        },
      );

      test(
        'fresh v27 DB and drifted v26->v27 DB have identical schemas',
        () async {
          final fresh = AppDatabase(executor: NativeDatabase.memory());
          addTearDown(fresh.close);
          final freshSchema = await _schemaMap(fresh);

          final file = File(
            '${Directory.systemTemp.path}/'
            'migration_27_${DateTime.now().microsecondsSinceEpoch}.sqlite',
          );
          addTearDown(() {
            if (file.existsSync()) file.deleteSync();
          });

          final seed = AppDatabase(executor: NativeDatabase(file));
          await seed.customStatement(
            'DROP INDEX IF EXISTS idx_ai_cache_kind_updated_at',
          );
          await seed.customStatement(
            'CREATE INDEX idx_ai_cache_kind_updated_at ON ai_cache (kind, updated_at)',
          );
          await seed.customStatement(
            'DROP INDEX IF EXISTS idx_videos_updated_at',
          );
          await seed.customStatement(
            'CREATE INDEX idx_videos_updated_at ON videos (updated_at)',
          );
          await seed.customStatement(
            'DROP INDEX IF EXISTS idx_audios_updated_at',
          );
          await seed.customStatement(
            'CREATE INDEX idx_audios_updated_at ON audios (updated_at)',
          );
          await seed.customStatement(
            'DROP INDEX IF EXISTS idx_echo_sessions_last_active',
          );
          await seed.customStatement(
            'CREATE INDEX idx_echo_sessions_last_active ON echo_sessions (last_active_at)',
          );
          await seed.customStatement(
            'DROP INDEX IF EXISTS idx_youtube_feed_entries_published',
          );
          await seed.customStatement(
            'CREATE INDEX idx_youtube_feed_entries_published ON youtube_feed_entries (published_at)',
          );
          await seed.customStatement(
            'CREATE INDEX idx_craft_entries_deleted_at ON craft_entries (deleted_at)',
          );
          await seed.customStatement(
            'CREATE INDEX idx_vocabulary_items_next_review_at '
            'ON vocabulary_items (next_review_at)',
          );
          await seed.customStatement(
            'CREATE INDEX idx_recordings_target ON recordings (target_type, target_id)',
          );
          await seed.customStatement(
            'CREATE INDEX idx_dictations_target ON dictations (target_type, target_id)',
          );
          for (final name in _newIndexes) {
            await seed.customStatement('DROP INDEX IF EXISTS $name');
          }
          await seed.customStatement('PRAGMA user_version = 26');
          await seed.close();

          final migrated = AppDatabase(executor: NativeDatabase(file));
          addTearDown(migrated.close);
          await migrated.customSelect('SELECT 1').get();
          final migratedSchema = await _schemaMap(migrated);

          expect(migratedSchema, equals(freshSchema));
        },
      );

      test('close is safe on unopened DBs and repeated close calls', () async {
        final unopened = AppDatabase(executor: NativeDatabase.memory());
        await unopened.close();
        await unopened.close();

        final opened = AppDatabase(executor: NativeDatabase.memory());
        await opened.customSelect('SELECT 1').get();
        await opened.close();
        await opened.close();
      });
    },
  );
}
