/// Root Drift database for Enjoy Player (native SQLite via drift_flutter).
library;

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import 'package:enjoy_player/core/logging/log.dart';

import 'daos/ai_cache_dao.dart';
import 'daos/audio_dao.dart';
import 'daos/craft_entry_dao.dart';
import 'daos/dictation_dao.dart';
import 'daos/echo_session_dao.dart';
import 'daos/recording_dao.dart';
import 'daos/settings_dao.dart';
import 'daos/sync_queue_dao.dart';
import 'daos/transcript_dao.dart';
import 'daos/transcript_fetch_state_dao.dart';
import 'daos/video_dao.dart';
import 'daos/vocabulary_context_dao.dart';
import 'daos/vocabulary_item_dao.dart';
import 'daos/vocabulary_review_dao.dart';
import 'daos/youtube_channel_subscription_dao.dart';
import 'daos/youtube_feed_entry_dao.dart';
import 'drift_isolate_setup.dart';
import 'migration_backup.dart';

import 'package:enjoy_player/domain/youtube_subscription_source.dart';

import 'tables/ai_cache.dart';
import 'tables/audios.dart';
import 'tables/craft_entries.dart';
import 'tables/dictations.dart';
import 'tables/echo_sessions.dart';
import 'tables/recordings.dart';
import 'tables/settings.dart';
import 'tables/sync_queue.dart';
import 'tables/transcript_fetch_states.dart';
import 'tables/transcripts.dart';
import 'tables/videos.dart';
import 'tables/vocabulary_contexts.dart';
import 'tables/vocabulary_items.dart';
import 'tables/vocabulary_reviews.dart';
import 'tables/youtube_channel_subscriptions.dart';
import 'tables/youtube_feed_entries.dart';

export 'daos/ai_cache_dao.dart';
export 'daos/audio_dao.dart';
export 'daos/craft_entry_dao.dart';
export 'daos/dictation_dao.dart';
export 'daos/echo_session_dao.dart';
export 'daos/recording_dao.dart';
export 'daos/settings_dao.dart';
export 'daos/sync_queue_dao.dart';
export 'daos/transcript_dao.dart';
export 'daos/transcript_fetch_state_dao.dart';
export 'daos/video_dao.dart';
export 'daos/vocabulary_context_dao.dart';
export 'daos/vocabulary_item_dao.dart';
export 'daos/vocabulary_review_dao.dart';
export 'daos/youtube_channel_subscription_dao.dart';
export 'daos/youtube_feed_entry_dao.dart';

part 'app_database.g.dart';
part 'app_database_migrations.dart';

final _log = logNamed('db.app_database');

@DriftDatabase(
  tables: [
    Videos,
    Audios,
    Transcripts,
    TranscriptFetchStates,
    EchoSessions,
    Recordings,
    Dictations,
    SyncQueue,
    SettingsKv,
    YoutubeChannelSubscriptions,
    YoutubeFeedEntries,
    AiCache,
    VocabularyItems,
    VocabularyContexts,
    VocabularyReviews,
    CraftEntries,
  ],
  daos: [
    VideoDao,
    AudioDao,
    TranscriptDao,
    TranscriptFetchStateDao,
    EchoSessionDao,
    RecordingDao,
    DictationDao,
    SyncQueueDao,
    SettingsDao,
    YoutubeChannelSubscriptionDao,
    YoutubeFeedEntryDao,
    AiCacheDao,
    VocabularyItemDao,
    VocabularyContextDao,
    VocabularyReviewDao,
    CraftEntryDao,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase({
    QueryExecutor? executor,
    String name = deviceGlobalDatabaseName,
    DriftNativeOptions? native,
    int readPool = defaultDriftReadPoolSize,
  }) : _dbName = name,
       super(
         executor ??
             openDriftBackgroundDatabase(
               name: name,
               options: native ?? defaultDriftNativeOptions(),
               readPool: readPool,
             ),
       );

  static const String _kCreateCraftLastTakePathIndexSql =
      'CREATE INDEX IF NOT EXISTS idx_craft_entries_last_take_path '
      'ON craft_entries (last_take_path) WHERE last_take_path IS NOT NULL';

  /// Drift file name for device-global settings (`enjoy_player.sqlite`).
  ///
  /// Per-user library data uses `enjoy_player_<userId>`.
  static const String deviceGlobalDatabaseName = 'enjoy_player';

  /// Drift / sqlite file name (no path) for this instance.
  ///
  /// Used by callers (e.g. `SyncCtrl._onSignedIn`) that need to know
  /// whether they are about to read the device-global DB or a per-user DB
  /// without having to inspect the executor.
  final String _dbName;
  bool _opened = false;
  bool _closed = false;

  /// Base name passed to [openDriftBackgroundDatabase] (no `.sqlite` suffix).
  String get databaseFileBaseName => _dbName;

  /// True when this instance serves the device-global settings file.
  bool get isDeviceGlobalDatabase => _dbName == deviceGlobalDatabaseName;

  @override
  int get schemaVersion => 27;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await m.database.customStatement(_kCreateCraftLastTakePathIndexSql);
    },
    onUpgrade: (m, from, to) async {
      await _runMigrations(m, from, to);
    },
    beforeOpen: (_) async {
      _opened = true;
    },
  );

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    if (_opened) {
      try {
        await customStatement('PRAGMA optimize;');
      } on Object catch (e, st) {
        _log.fine('PRAGMA optimize before close skipped', e, st);
      }
    }
    await super.close();
  }
}
