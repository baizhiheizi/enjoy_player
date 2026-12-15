part of 'app_database.dart';

extension _AppDatabaseMigrations on AppDatabase {
  /// Explicit schema steps — no blanket table drops without [backupToJson].
  Future<void> _runMigrations(Migrator m, int from, int to) async {
    if (from >= to) return;

    var current = from;
    while (current < to) {
      if (current < 6 && to >= 7) {
        final backupPath = await backupToJson(
          m.database,
          from: current,
          to: to,
        );
        if (backupPath == null) {
          throw StateError(
            'Aborting the pre-v6 → $to upgrade: the JSON backup under '
            '{applicationSupport}/migrations did not land, so dropping the '
            'legacy tables would destroy the library with no recoverable '
            'snapshot. Free disk space or fix write permissions on the '
            'application-support directory, then relaunch — the legacy tables '
            'are untouched and the upgrade retries from version $current.',
          );
        }
        _log.warning(
          'pre-v6 JSON backup written to $backupPath before destructive '
          'migration ($current → $to)',
        );
        await _dropLegacyTables(m);
        await m.createAll();
        return;
      }

      final next = current + 1;
      if (next == 7) {
        await m.createTable(youtubeChannelSubscriptions);
        await m.createTable(youtubeFeedEntries);
      } else if (next == 8) {
        await _addColumnIfMissing(
          m,
          youtubeFeedEntries,
          youtubeFeedEntries.durationSeconds,
        );
      } else if (next == 9) {
        await m.database.customStatement(
          'CREATE INDEX IF NOT EXISTS idx_transcript_fetch_states_target '
          'ON transcript_fetch_states (target_type, target_id)',
        );
      } else if (next == 10) {
        await _addColumnIfMissing(
          m,
          youtubeChannelSubscriptions,
          youtubeChannelSubscriptions.language,
        );
      } else if (next == 11) {
        await _addColumnIfMissing(m, echoSessions, echoSessions.blurActive);
      } else if (next == 12) {
        await m.database.customStatement(
          'CREATE TABLE IF NOT EXISTS ai_cache ('
          'kind TEXT NOT NULL, '
          'key TEXT NOT NULL, '
          'payload_json TEXT NOT NULL, '
          'updated_at INTEGER NOT NULL, '
          'PRIMARY KEY (kind, key))',
        );
        await m.database.customStatement(
          'CREATE INDEX IF NOT EXISTS idx_ai_cache_kind_updated_at '
          'ON ai_cache (kind, updated_at DESC)',
        );
      } else if (next == 13) {
        await _addColumnIfMissing(
          m,
          youtubeChannelSubscriptions,
          youtubeChannelSubscriptions.sourceType,
        );
        await _addColumnIfMissing(
          m,
          youtubeChannelSubscriptions,
          youtubeChannelSubscriptions.feedUrl,
        );
        await m.database.customStatement(
          'UPDATE youtube_channel_subscriptions '
          "SET source_type = 'channel' WHERE source_type IS NULL",
        );
        await m.database.customStatement(
          'UPDATE youtube_channel_subscriptions SET feed_url = '
          "'https://worker.enjoy.bot/youtube/channel/' || channel_id || '?format=json' "
          'WHERE feed_url IS NULL',
        );
      } else if (next == 14) {
        await _addColumnIfMissing(m, videos, videos.localMtimeMs);
        await _addColumnIfMissing(m, audios, audios.localMtimeMs);
      } else if (next == 15) {
        await m.createTable(vocabularyItems);
        await m.createTable(vocabularyContexts);
        await m.createTable(vocabularyReviews);
        await m.database.customStatement(
          'CREATE INDEX IF NOT EXISTS idx_vocabulary_items_word_language '
          'ON vocabulary_items (word, language)',
        );
        await m.database.customStatement(
          'CREATE INDEX IF NOT EXISTS idx_vocabulary_items_next_review_at '
          'ON vocabulary_items (next_review_at)',
        );
        await m.database.customStatement(
          'CREATE INDEX IF NOT EXISTS idx_vocabulary_items_status '
          'ON vocabulary_items (status)',
        );
        await m.database.customStatement(
          'CREATE INDEX IF NOT EXISTS idx_vocabulary_contexts_item_id '
          'ON vocabulary_contexts (vocabulary_item_id)',
        );
        await m.database.customStatement(
          'CREATE INDEX IF NOT EXISTS idx_vocabulary_contexts_item_source '
          'ON vocabulary_contexts (vocabulary_item_id, source_type, source_id)',
        );
        await m.database.customStatement(
          'CREATE INDEX IF NOT EXISTS idx_vocabulary_reviews_item_at '
          'ON vocabulary_reviews (vocabulary_item_id, at)',
        );
      } else if (next == 16) {
        await m.database.customStatement(
          'CREATE INDEX IF NOT EXISTS idx_transcripts_target '
          'ON transcripts (target_type, target_id)',
        );
        await m.database.customStatement(
          'CREATE INDEX IF NOT EXISTS idx_recordings_target '
          'ON recordings (target_type, target_id)',
        );
        await m.database.customStatement(
          'CREATE INDEX IF NOT EXISTS idx_echo_sessions_target_active '
          'ON echo_sessions (target_type, target_id, last_active_at)',
        );
        await m.database.customStatement(
          'CREATE INDEX IF NOT EXISTS idx_videos_provider_vid '
          'ON videos (provider, vid)',
        );
        await m.database.customStatement(
          'CREATE INDEX IF NOT EXISTS idx_videos_local_uri '
          'ON videos (local_uri)',
        );
        await m.database.customStatement(
          'CREATE INDEX IF NOT EXISTS idx_audios_local_uri '
          'ON audios (local_uri)',
        );
        await m.database.customStatement(
          'CREATE INDEX IF NOT EXISTS idx_audios_md5 '
          'ON audios (md5)',
        );
        await m.database.customStatement(
          'CREATE INDEX IF NOT EXISTS idx_dictations_target '
          'ON dictations (target_type, target_id)',
        );
        await m.database.customStatement(
          'CREATE INDEX IF NOT EXISTS idx_youtube_feed_entries_channel_published '
          'ON youtube_feed_entries (channel_id, published_at)',
        );
        await m.database.customStatement(
          'CREATE INDEX IF NOT EXISTS idx_youtube_feed_entries_published '
          'ON youtube_feed_entries (published_at DESC)',
        );
        await m.database.customStatement(
          'CREATE INDEX IF NOT EXISTS idx_sync_queue_retry_created '
          'ON sync_queue (retry_count, created_at)',
        );
      } else if (next == 17) {
        await _addColumnIfMissing(m, videos, videos.bookmarkData);
        await _addColumnIfMissing(m, audios, audios.bookmarkData);
      } else if (next == 18) {
        await m.database.customStatement(
          'DELETE FROM sync_queue WHERE id NOT IN ('
          'SELECT MAX(id) FROM sync_queue '
          'GROUP BY entity_type, entity_id, action)',
        );
      } else if (next == 19) {
        await m.database.customStatement(
          'CREATE INDEX IF NOT EXISTS idx_videos_updated_at '
          'ON videos (updated_at DESC)',
        );
        await m.database.customStatement(
          'CREATE INDEX IF NOT EXISTS idx_audios_updated_at '
          'ON audios (updated_at DESC)',
        );
      } else if (next == 20) {
        await m.database.customStatement(
          'CREATE INDEX IF NOT EXISTS idx_sync_queue_created_at '
          'ON sync_queue (created_at)',
        );
        await _addColumnIfMissing(m, aiCache, aiCache.sourceLanguage);
        await _addColumnIfMissing(m, aiCache, aiCache.targetLanguage);
        await m.database.customStatement(
          'CREATE INDEX IF NOT EXISTS idx_ai_cache_lang_pair '
          'ON ai_cache (source_language, target_language)',
        );
        await _backfillAiCacheLanguagePairs(m.database);
      } else if (next == 21) {
        await m.database.customStatement(
          'CREATE INDEX IF NOT EXISTS idx_audios_provider '
          'ON audios (provider)',
        );
      } else if (next == 22) {
        await m.database.customStatement(
          'CREATE INDEX IF NOT EXISTS idx_sync_queue_entity_action '
          'ON sync_queue (entity_type, entity_id, action)',
        );
        await m.database.customStatement(
          'CREATE INDEX IF NOT EXISTS idx_echo_sessions_last_active '
          'ON echo_sessions (last_active_at DESC)',
        );
      } else if (next == 23) {
        await m.createTable(craftEntries);
        await m.database.customStatement(
          'CREATE INDEX IF NOT EXISTS idx_craft_entries_created_at '
          'ON craft_entries (created_at)',
        );
        await m.database.customStatement(
          'CREATE INDEX IF NOT EXISTS idx_craft_entries_updated_at '
          'ON craft_entries (updated_at)',
        );
        await m.database.customStatement(
          'CREATE INDEX IF NOT EXISTS idx_craft_entries_deleted_at '
          'ON craft_entries (deleted_at)',
        );
      } else if (next == 24) {
        await _addColumnIfMissing(
          m,
          craftEntries,
          craftEntries.lastAssessmentJson,
        );
        await _addColumnIfMissing(
          m,
          craftEntries,
          craftEntries.lastAssessmentVariant,
        );
        await _addColumnIfMissing(m, craftEntries, craftEntries.lastTakePath);
      } else if (next == 25) {
        await m.database.customStatement(
          'DROP INDEX IF EXISTS idx_transcript_fetch_states_target',
        );
        await m.database.customStatement(
          'DROP INDEX IF EXISTS idx_vocabulary_contexts_item_id',
        );
        await m.database.customStatement(
          'DELETE FROM sync_queue WHERE id NOT IN ('
          'SELECT MAX(id) FROM sync_queue '
          'GROUP BY entity_type, entity_id, action)',
        );
        await m.database.customStatement(
          'DROP INDEX IF EXISTS idx_sync_queue_entity_action',
        );
        await m.database.customStatement(
          'CREATE UNIQUE INDEX IF NOT EXISTS idx_sync_queue_entity_action '
          'ON sync_queue (entity_type, entity_id, action)',
        );
        await m.database.customStatement(
          'CREATE INDEX IF NOT EXISTS idx_videos_created_at '
          'ON videos (created_at DESC)',
        );
        await m.database.customStatement(
          'CREATE INDEX IF NOT EXISTS idx_videos_provider_updated_created '
          'ON videos (provider, updated_at DESC, created_at DESC)',
        );
        await m.database.customStatement(
          'CREATE INDEX IF NOT EXISTS idx_audios_created_at '
          'ON audios (created_at DESC)',
        );
        await m.database.customStatement(
          'CREATE INDEX IF NOT EXISTS idx_audios_provider_updated_created '
          'ON audios (provider, updated_at DESC, created_at DESC)',
        );
        await m.database.customStatement(
          'CREATE INDEX IF NOT EXISTS idx_vocabulary_items_language '
          'ON vocabulary_items (language)',
        );
        await m.database.customStatement(
          'CREATE INDEX IF NOT EXISTS idx_vocabulary_items_review_due '
          'ON vocabulary_items (next_review_at, last_reviewed_at)',
        );
        await m.database.customStatement(
          'CREATE INDEX IF NOT EXISTS idx_recordings_target_created '
          'ON recordings (target_type, target_id, created_at, reference_start, reference_duration)',
        );
        await m.database.customStatement(
          'CREATE INDEX IF NOT EXISTS idx_recordings_echo_region '
          'ON recordings (target_type, target_id, language, reference_start)',
        );
        await m.database.customStatement(
          'CREATE INDEX IF NOT EXISTS idx_dictations_target_created '
          'ON dictations (target_type, target_id, created_at, reference_start_ms, reference_duration_ms)',
        );
        await m.database.customStatement(
          'CREATE INDEX IF NOT EXISTS idx_dictations_echo_region '
          'ON dictations (target_type, target_id, reference_start_ms, reference_duration_ms, created_at)',
        );
        await m.database.customStatement(
          'CREATE INDEX IF NOT EXISTS idx_craft_entries_deleted_created '
          'ON craft_entries (deleted_at, created_at DESC)',
        );
      }
      current = next;
    }
  }

  /// Adds [column] to [table] unless it already exists.
  ///
  /// Unlike `CREATE TABLE IF NOT EXISTS` (which drift's [Migrator.createTable]
  /// uses by default), `ALTER TABLE ... ADD COLUMN` has no idempotent form in
  /// SQLite. A migration that ran partway on a previous launch (e.g. crashed
  /// on a later step) can leave the column already present with
  /// `schemaVersion` unchanged, so re-running this step unconditionally would
  /// throw `duplicate column name` on every subsequent launch — before
  /// logging is even initialized, silently hanging the app at a blank window.
  Future<void> _addColumnIfMissing(
    Migrator m,
    TableInfo table,
    GeneratedColumn column,
  ) async {
    final rows = await m.database
        .customSelect(
          'SELECT 1 FROM pragma_table_info(?) WHERE name = ?',
          variables: [
            Variable.withString(table.actualTableName),
            Variable.withString(column.name),
          ],
        )
        .get();
    if (rows.isNotEmpty) return;
    await m.addColumn(table, column);
  }

  /// Migration 20 (issue #827 C4): projects the language pair out of each
  /// cached AI payload into the new `source_language` / `target_language`
  /// columns so pair eviction can match indexed columns instead of
  /// scanning `payload_json` with a leading-wildcard `LIKE`.
  Future<void> _backfillAiCacheLanguagePairs(GeneratedDatabase db) =>
      db.customUpdate(
        'UPDATE ai_cache SET '
        'source_language = CASE WHEN json_valid(payload_json) '
        "THEN json_extract(payload_json, '\$.sourceLanguage') ELSE NULL END, "
        'target_language = CASE WHEN json_valid(payload_json) '
        "THEN json_extract(payload_json, '\$.targetLanguage') ELSE NULL END "
        'WHERE source_language IS NULL AND target_language IS NULL',
        updates: {aiCache},
      );

  Future<void> _dropLegacyTables(Migrator m) async {
    const tables = <String>[
      'sync_queue',
      'dictations',
      'recordings',
      'echo_sessions',
      'transcripts',
      'transcript_fetch_states',
      'youtube_feed_entries',
      'youtube_channel_subscriptions',
      'videos',
      'audios',
      'playback_sessions',
      'media',
      'settings',
    ];
    for (final name in tables) {
      await m.database.customStatement('DROP TABLE IF EXISTS $name');
    }
  }
}
