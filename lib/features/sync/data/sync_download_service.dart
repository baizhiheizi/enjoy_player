import 'package:enjoy_player/core/json/json_cast.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/utils/file_cleanup.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/settings_keys.dart';
import 'package:enjoy_player/data/api/services/craft_entries_api.dart';
import 'package:enjoy_player/data/api/services/vocabulary_api.dart';
import 'package:enjoy_player/features/sync/data/sync_page_upsert.dart';
import 'package:enjoy_player/features/sync/data/sync_pull_feed.dart';
import 'package:enjoy_player/features/sync/data/sync_serializers.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';

final _log = logNamed('sync.download');

class SyncDownloadService {
  SyncDownloadService({
    required this._db,
    required this._vocabularyApi,
    this._craftEntriesApi,
  });

  final AppDatabase _db;
  final VocabularyApi _vocabularyApi;
  final CraftEntriesApi? _craftEntriesApi;

  static const _pageSize = 200;

  /// Word-book continuity (ADR-0054): unlike media, vocabulary pulls on
  /// every signed-in sync rather than only via manual "Add to library".
  Future<SyncResult> downloadVocabulary() => _queueVocabularyPull(fresh: false);

  /// Resets both vocabulary cursors and pulls the full server word book.
  Future<SyncResult> downloadVocabularyFresh() =>
      _queueVocabularyPull(fresh: true);

  Future<SyncResult> downloadCraftEntries({bool resetCursor = false}) {
    final api = _craftEntriesApi;
    if (api == null) {
      return Future.value(
        const SyncResult(success: true, synced: 0, failed: 0),
      );
    }
    return SyncPullFeed.forDatabase(_db).run(
      SettingsKeys.syncCursorCraftEntry.name,
      fresh: resetCursor,
      () => _downloadEntityInternal<CraftEntryRow>(
        resetCursor: resetCursor,
        cursorKey: SettingsKeys.syncCursorCraftEntry,
        fetchPage: ({int? limit, String? updatedAfter}) async {
          final raw = await api.list(
            limit: limit,
            updatedAfter: updatedAfter,
            includeDeleted: true,
          );
          return raw.map<Map<String, dynamic>>(castJsonObject).toList();
        },
        getManyByIds: _db.craftEntryDao.getManyByIds,
        getLocal: _db.craftEntryDao.getById,
        upsertRows: _db.craftEntryDao.upsertRows,
        insertRow: _db.craftEntryDao.insertRow,
        merge: mergeCraftEntryLastWriteWins,
        onTombstone: _deleteCraftEntryAndTake,
        onTombstones: _deleteCraftEntriesAndTakes,
      ),
    );
  }

  Future<void> _deleteCraftEntryAndTake(String id) async {
    final row = await _db.craftEntryDao.getById(id);
    await _db.craftEntryDao.deleteId(id);
    await deleteFileIfExists(row?.lastTakePath, log: _log);
  }

  Future<void> _deleteCraftEntriesAndTakes(List<String> ids) async {
    final rows = await _db.craftEntryDao.getManyByIds(ids);
    await _db.craftEntryDao.deleteManyByIds(ids);
    for (final row in rows.values) {
      await deleteFileIfExists(row.lastTakePath, log: _log);
    }
  }

  Future<SyncResult> _queueVocabularyPull({required bool fresh}) =>
      SyncPullFeed.forDatabase(
        _db,
      ).vocabulary(fresh, () => _downloadVocabulary(resetCursor: fresh));

  Future<SyncResult> _downloadVocabulary({required bool resetCursor}) async {
    final results = await Future.wait([
      _downloadVocabularyItemsInternal(resetCursor: resetCursor),
      _downloadVocabularyContextsInternal(resetCursor: resetCursor),
    ]);
    return results[0].merge(results[1]);
  }

  Future<SyncResult> _downloadVocabularyItemsInternal({
    required bool resetCursor,
  }) {
    return _downloadEntityInternal<VocabularyItemRow>(
      resetCursor: resetCursor,
      cursorKey: SettingsKeys.syncCursorVocabularyItem,
      fetchPage: ({int? limit, String? updatedAfter}) async {
        final raw = await _vocabularyApi.vocabularyItems(
          limit: limit,
          updatedAfter: updatedAfter,
        );
        return raw.map<Map<String, dynamic>>(castJsonObject).toList();
      },
      getManyByIds: _db.vocabularyItemDao.getManyByIds,
      getLocal: _db.vocabularyItemDao.getById,
      upsertRows: _db.vocabularyItemDao.upsertRows,
      insertRow: _db.vocabularyItemDao.updateRow,
      merge: mergeVocabularyItemConflict,
    );
  }

  Future<SyncResult> _downloadVocabularyContextsInternal({
    required bool resetCursor,
  }) {
    return _downloadEntityInternal<VocabularyContextRow>(
      resetCursor: resetCursor,
      cursorKey: SettingsKeys.syncCursorVocabularyContext,
      fetchPage: ({int? limit, String? updatedAfter}) async {
        final raw = await _vocabularyApi.vocabularyContexts(
          limit: limit,
          updatedAfter: updatedAfter,
        );
        return raw.map<Map<String, dynamic>>(castJsonObject).toList();
      },
      getManyByIds: _db.vocabularyContextDao.getManyByIds,
      getLocal: _db.vocabularyContextDao.getById,
      upsertRows: _db.vocabularyContextDao.upsertRows,
      insertRow: _db.vocabularyContextDao.updateRow,
      merge: mergeVocabularyContextLastWriteWins,
    );
  }

  Future<SyncResult> _downloadEntityInternal<E>({
    required bool resetCursor,
    required SettingKey<String?> cursorKey,
    required Future<List<Map<String, dynamic>>> Function({
      int? limit,
      String? updatedAfter,
    })
    fetchPage,
    required Future<Map<String, E>> Function(List<String> ids) getManyByIds,
    required Future<E?> Function(String id) getLocal,
    required Future<void> Function(List<E> rows) upsertRows,
    required Future<void> Function(E row) insertRow,
    required E Function({
      required E? local,
      required Map<String, dynamic> server,
    })
    merge,
    Future<void> Function(String id)? onTombstone,
    Future<void> Function(List<String> ids)? onTombstones,
  }) {
    return downloadPagedEntities<E>(
      settingsDao: _db.settingsDao,
      cursorKey: cursorKey,
      pageSize: _pageSize,
      resetCursor: resetCursor,
      fetchPage: fetchPage,
      getManyByIds: getManyByIds,
      getLocal: getLocal,
      upsertRows: upsertRows,
      insertRow: insertRow,
      merge: merge,
      onTombstone: onTombstone,
      onTombstones: onTombstones,
      log: _log,
    );
  }
}
