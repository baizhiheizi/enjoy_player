import 'dart:io';

import 'package:drift/drift.dart' show Variable;
import 'package:drift/native.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/transcript_row.dart';
import 'package:enjoy_player/features/sync/data/sync_queue_repository.dart';
import 'package:flutter_test/flutter_test.dart';

const _newIndexes = <String>[
  'idx_videos_created_at',
  'idx_videos_provider_updated_created',
  'idx_audios_created_at',
  'idx_audios_provider_updated_created',
  'idx_vocabulary_items_language',
  'idx_vocabulary_items_review_due',
  'idx_recordings_target_created',
  'idx_recordings_echo_region',
  'idx_dictations_target_created',
  'idx_dictations_echo_region',
  'idx_craft_entries_deleted_created',
];

const _droppedIndexes = <String>[
  'idx_transcript_fetch_states_target',
  'idx_vocabulary_contexts_item_id',
];

Future<Set<String>> _indexNames(AppDatabase db) async {
  final rows = await db
      .customSelect(
        "SELECT name FROM sqlite_master WHERE type = 'index' AND name LIKE 'idx_%'",
      )
      .get();
  return rows.map((r) => r.read<String>('name')).toSet();
}

Future<String> _explain(
  AppDatabase db,
  String sql, [
  List<Variable<Object>> variables = const [],
]) async {
  final rows = await db
      .customSelect('EXPLAIN QUERY PLAN $sql', variables: variables)
      .get();
  return rows.map((r) => r.read<String>('detail')).join('\n');
}

void main() {
  group('migration 25 — indexes, sync_queue unique, and stream dedupe', () {
    test('schemaVersion is at least 25', () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      expect(db.schemaVersion, greaterThanOrEqualTo(25));
    });

    test('fresh DB creates all v25 indexes and omits redundant ones', () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);

      final names = await _indexNames(db);
      expect(names, containsAll(_newIndexes));
      for (final dropped in _droppedIndexes) {
        expect(names, isNot(contains(dropped)));
      }

      final uniqueRows = await db
          .customSelect(
            "SELECT \"unique\" AS is_unique FROM pragma_index_list('sync_queue') "
            "WHERE name = 'idx_sync_queue_entity_action'",
          )
          .get();
      expect(uniqueRows, hasLength(1));
      expect(uniqueRows.single.read<int>('is_unique'), 1);
    });

    test(
      'upgrade from v24 updates indexes and deduplicates sync_queue',
      () async {
        final file = File(
          '${Directory.systemTemp.path}/'
          'migration_25_${DateTime.now().microsecondsSinceEpoch}.sqlite',
        );
        addTearDown(() {
          if (file.existsSync()) file.deleteSync();
        });

        final seed = AppDatabase(executor: NativeDatabase(file));
        for (final name in _newIndexes) {
          await seed.customStatement('DROP INDEX IF EXISTS $name');
        }
        await seed.customStatement(
          'CREATE INDEX IF NOT EXISTS idx_transcript_fetch_states_target '
          'ON transcript_fetch_states (target_type, target_id)',
        );
        await seed.customStatement(
          'CREATE INDEX IF NOT EXISTS idx_vocabulary_contexts_item_id '
          'ON vocabulary_contexts (vocabulary_item_id)',
        );
        await seed.customStatement(
          'DROP INDEX IF EXISTS idx_sync_queue_entity_action',
        );
        await seed.customStatement(
          'CREATE INDEX idx_sync_queue_entity_action '
          'ON sync_queue (entity_type, entity_id, action)',
        );
        await seed.syncQueueDao.enqueue(
          entityType: 'Video',
          entityId: 'v1',
          action: 'update',
          payloadJson: '{"rev":1}',
        );
        await seed.syncQueueDao.enqueue(
          entityType: 'Video',
          entityId: 'v1',
          action: 'update',
          payloadJson: '{"rev":2}',
        );
        await seed.customStatement('PRAGMA user_version = 24');
        await seed.close();

        final reopened = AppDatabase(executor: NativeDatabase(file));
        addTearDown(reopened.close);
        await reopened.customSelect('SELECT 1').get();

        final names = await _indexNames(reopened);
        expect(names, containsAll(_newIndexes));
        for (final dropped in _droppedIndexes) {
          expect(names, isNot(contains(dropped)));
        }

        final queueRows = await reopened.select(reopened.syncQueue).get();
        expect(queueRows, hasLength(1));
        expect(queueRows.single.payloadJson, '{"rev":2}');

        final uniqueRows = await reopened
            .customSelect(
              "SELECT \"unique\" AS is_unique FROM pragma_index_list('sync_queue') "
              "WHERE name = 'idx_sync_queue_entity_action'",
            )
            .get();
        expect(uniqueRows.single.read<int>('is_unique'), 1);
      },
    );

    test(
      'EXPLAIN QUERY PLAN uses indexes without temp B-trees or scans',
      () async {
        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);

        final videosAll = await _explain(
          db,
          'SELECT id, title FROM videos ORDER BY created_at DESC',
        );
        expect(videosAll, contains('idx_videos_created_at'));
        expect(videosAll, isNot(contains('TEMP B-TREE')));

        final videosProvider = await _explain(
          db,
          'SELECT id, title FROM videos WHERE provider = ? '
          'ORDER BY updated_at DESC, created_at DESC',
          [Variable.withString('youtube')],
        );
        expect(videosProvider, contains('idx_videos_provider_updated_created'));
        expect(videosProvider, isNot(contains('TEMP B-TREE')));

        final audiosAll = await _explain(
          db,
          'SELECT id, title FROM audios ORDER BY created_at DESC',
        );
        expect(audiosAll, contains('idx_audios_created_at'));
        expect(audiosAll, isNot(contains('TEMP B-TREE')));

        final audiosProvider = await _explain(
          db,
          'SELECT id, title FROM audios WHERE provider = ? '
          'ORDER BY updated_at DESC, created_at DESC',
          [Variable.withString('craft')],
        );
        expect(audiosProvider, contains('idx_audios_provider_updated_created'));
        expect(audiosProvider, isNot(contains('TEMP B-TREE')));

        final vocabByLang = await _explain(
          db,
          'SELECT * FROM vocabulary_items WHERE language = ? ORDER BY rowid ASC',
          [Variable.withString('en')],
        );
        expect(vocabByLang, contains('idx_vocabulary_items_language'));
        expect(vocabByLang, isNot(contains('SCAN vocabulary_items')));

        final vocabDue = await _explain(
          db,
          'SELECT COUNT(*) AS due FROM vocabulary_items '
          "WHERE next_review_at <= CAST(strftime('%s', 'now') AS INTEGER) "
          'AND (last_reviewed_at IS NULL OR next_review_at > last_reviewed_at)',
        );
        expect(
          vocabDue,
          contains('COVERING INDEX idx_vocabulary_items_review_due'),
        );

        final recTimings = await _explain(
          db,
          'SELECT reference_start, reference_duration, created_at '
          'FROM recordings WHERE target_type = ? AND target_id = ? '
          'ORDER BY created_at DESC',
          [Variable.withString('Video'), Variable.withString('v1')],
        );
        expect(
          recTimings,
          contains('COVERING INDEX idx_recordings_target_created'),
        );
        expect(recTimings, isNot(contains('TEMP B-TREE')));

        final recEcho = await _explain(
          db,
          'SELECT * FROM recordings '
          'WHERE target_type = ? AND target_id = ? AND language = ? '
          'AND reference_start < ? AND (reference_start + reference_duration) > ?',
          [
            Variable.withString('Video'),
            Variable.withString('v1'),
            Variable.withString('en'),
            Variable.withInt(5000),
            Variable.withInt(1000),
          ],
        );
        expect(recEcho, contains('idx_recordings_echo_region'));

        final dictTimings = await _explain(
          db,
          'SELECT reference_start_ms, reference_duration_ms, created_at '
          'FROM dictations WHERE target_type = ? AND target_id = ? '
          'ORDER BY created_at DESC',
          [Variable.withString('Video'), Variable.withString('v1')],
        );
        expect(
          dictTimings,
          contains('COVERING INDEX idx_dictations_target_created'),
        );
        expect(dictTimings, isNot(contains('TEMP B-TREE')));

        final dictEcho = await _explain(
          db,
          'SELECT * FROM dictations '
          'WHERE target_type = ? AND target_id = ? '
          'AND reference_start_ms = ? AND reference_duration_ms = ? '
          'ORDER BY created_at DESC',
          [
            Variable.withString('Video'),
            Variable.withString('v1'),
            Variable.withInt(100),
            Variable.withInt(200),
          ],
        );
        expect(dictEcho, contains('idx_dictations_echo_region'));
        expect(dictEcho, isNot(contains('TEMP B-TREE')));

        final craftActive = await _explain(
          db,
          'SELECT * FROM craft_entries WHERE deleted_at IS NULL '
          'ORDER BY created_at DESC',
        );
        expect(craftActive, contains('idx_craft_entries_deleted_created'));
        expect(craftActive, isNot(contains('TEMP B-TREE')));

        final craftToday = await _explain(
          db,
          'SELECT * FROM craft_entries WHERE deleted_at IS NULL '
          'AND created_at >= ? ORDER BY created_at ASC',
          [Variable.withInt(1700000000)],
        );
        expect(craftToday, contains('idx_craft_entries_deleted_created'));
        expect(craftToday, isNot(contains('TEMP B-TREE')));
      },
    );

    test(
      'SyncQueueRepository.addOrUpsert uses ON CONFLICT RETURNING id and preserves retry state',
      () async {
        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        final repo = SyncQueueRepository(db);

        final id1 = await repo.addOrUpsert(
          entityType: 'Video',
          entityId: 'v-1',
          action: 'update',
          payloadJson: '{"title":"A"}',
        );
        await repo.markAttempted(id1, error: 'timeout');

        final id2 = await repo.addOrUpsert(
          entityType: 'Video',
          entityId: 'v-1',
          action: 'update',
          payloadJson: '{"title":"B"}',
        );

        expect(id2, id1);
        final rows = await db.select(db.syncQueue).get();
        expect(rows, hasLength(1));
        expect(rows.single.payloadJson, '{"title":"B"}');
        expect(rows.single.retryCount, 1);
        expect(rows.single.error, 'timeout');
      },
    );

    test('TranscriptDao.deleteForTarget and DAO stream dedupe', () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);

      final now = DateTime.utc(2026, 1, 1);
      final summaryA = TranscriptTrackSummary(
        id: 't1',
        targetType: 'Audio',
        targetId: 'a1',
        language: 'en',
        source: 'ai',
        label: 'English',
        trackIndex: 0,
        createdAt: now,
        updatedAt: now,
      );
      final summaryB = TranscriptTrackSummary(
        id: 't1',
        targetType: 'Audio',
        targetId: 'a1',
        language: 'en',
        source: 'ai',
        label: 'English',
        trackIndex: 0,
        createdAt: now,
        updatedAt: now,
      );
      expect(summaryA, equals(summaryB));
      expect(summaryA.hashCode, equals(summaryB.hashCode));

      await db.transcriptDao.upsert(
        buildTranscriptRow(
          id: 't1',
          targetType: 'Audio',
          targetId: 'a1',
          language: 'en',
          source: 'ai',
          timelineJson: '[]',
          createdAt: now,
        ),
      );
      await db.transcriptDao.upsert(
        buildTranscriptRow(
          id: 't2',
          targetType: 'Audio',
          targetId: 'a2',
          language: 'en',
          source: 'ai',
          timelineJson: '[]',
          createdAt: now,
        ),
      );

      final revEmissions = <({DateTime updatedAt, int jsonLength})?>[];
      final summaryEmissions = <List<TranscriptTrackSummary>>[];
      final revSub = db.transcriptDao
          .watchRevisionById('t1')
          .listen(revEmissions.add);
      final sumSub = db.transcriptDao
          .watchSummariesForTarget('Audio', 'a1')
          .listen(summaryEmissions.add);

      await Future<void>.delayed(const Duration(milliseconds: 50));
      final revBase = revEmissions.length;
      final sumBase = summaryEmissions.length;

      await db.transcriptDao.upsert(
        buildTranscriptRow(
          id: 't2',
          targetType: 'Audio',
          targetId: 'a2',
          language: 'en',
          source: 'ai',
          timelineJson: '[{"text":"hi"}]',
          createdAt: now,
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 80));
      expect(revEmissions.length, revBase);
      expect(summaryEmissions.length, sumBase);

      await db.transcriptDao.deleteForTarget('Audio', 'a1');
      expect(await db.transcriptDao.listForTarget('Audio', 'a1'), isEmpty);
      expect(await db.transcriptDao.listForTarget('Audio', 'a2'), hasLength(1));

      await revSub.cancel();
      await sumSub.cancel();
    });
  });
}
