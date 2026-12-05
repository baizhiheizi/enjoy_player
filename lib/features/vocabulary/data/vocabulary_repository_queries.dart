part of 'vocabulary_repository.dart';

extension _VocabularyRepositoryQueries on VocabularyRepository {
  Future<VocabularyItem?> _getItem(String id) async {
    final row = await _db.vocabularyItemDao.getById(id);
    return row == null ? null : _itemFromRow(row);
  }

  Future<VocabularyItem?> _updateItemExplanation({
    required String itemId,
    required String? explanation,
    DateTime? now,
  }) async {
    final at = now ?? DateTime.now();
    final row = await _db.vocabularyItemDao.getById(itemId);
    if (row == null) return null;
    final updated = row.copyWith(
      explanation: Value(explanation),
      updatedAt: at,
    );
    await _db.vocabularyItemDao.updateRow(updated);
    await enqueueSync?.call(
      SyncEntityType.vocabularyItem,
      itemId,
      SyncAction.update,
    );
    return _itemFromRow(updated);
  }

  Future<VocabularyContext?> _updateContextExplanation({
    required String contextId,
    required String? explanation,
    DateTime? now,
  }) async {
    final at = now ?? DateTime.now();
    final row = await _db.vocabularyContextDao.getById(contextId);
    if (row == null) return null;
    final updated = row.copyWith(
      explanation: Value(explanation),
      updatedAt: at,
    );
    await _db.vocabularyContextDao.updateRow(updated);
    await enqueueSync?.call(
      SyncEntityType.vocabularyContext,
      contextId,
      SyncAction.update,
    );
    return _contextFromRow(updated);
  }

  Future<VocabularyItem?> _findByWord({
    required String word,
    required String language,
    required String targetLanguage,
  }) async {
    final row = await _db.vocabularyItemDao.getByWordLanguageTarget(
      word: normalizeWord(word),
      language: language,
      targetLanguage: targetLanguage,
    );
    return row == null ? null : _itemFromRow(row);
  }

  Future<List<VocabularyContext>> _getContextsForItem(String itemId) async {
    final rows = await _db.vocabularyContextDao.getByItemId(itemId);
    return rows.map(_contextFromRow).toList();
  }

  Future<Map<String, String>> _firstContextTextsForItems(
    Iterable<String> itemIds,
  ) => _db.vocabularyContextDao.firstContextTextsByItemIds(itemIds);

  Future<Map<String, List<VocabularyContext>>> _getContextsForItems(
    Iterable<String> itemIds,
  ) async {
    final rows = await _db.vocabularyContextDao.getByItemIds(itemIds);
    final byItemId = <String, List<VocabularyContext>>{};
    for (final row in rows) {
      (byItemId[row.vocabularyItemId] ??= []).add(_contextFromRow(row));
    }
    for (final list in byItemId.values) {
      if (list.length > 1) {
        list.sort((a, b) => a.createdAt.compareTo(b.createdAt));
      }
    }
    return byItemId;
  }

  Future<List<VocabularyItem>> _listAll() async {
    final rows = await _db.vocabularyItemDao.listAll();
    return rows.map(_itemFromRow).toList();
  }

  Future<
    ({
      List<VocabularyItem> items,
      Map<String, List<VocabularyContext>> contextsByItemId,
    })
  >
  _loadExportBundle() async {
    final items = await listAll();
    final allContexts = await _db.vocabularyContextDao.getByItemIds(
      items.map((e) => e.id),
    );
    final contextsByItemId = <String, List<VocabularyContext>>{};
    for (final row in allContexts) {
      final ctx = _contextFromRow(row);
      (contextsByItemId[row.vocabularyItemId] ??= []).add(ctx);
    }
    return (items: items, contextsByItemId: contextsByItemId);
  }

  Stream<List<VocabularyItem>> _watchAll() => _db.vocabularyItemDao
      .watchAll()
      .map((rows) => rows.map(_itemFromRow).toList())
      .distinctBy(_itemListEquals);
}

bool _itemListEquals(List<VocabularyItem> a, List<VocabularyItem> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
