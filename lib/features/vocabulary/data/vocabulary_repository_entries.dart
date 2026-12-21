part of 'vocabulary_repository.dart';

extension _VocabularyRepositoryEntries on VocabularyRepository {
  Future<AddVocabularyResult> _addWithContext({
    required String word,
    required String language,
    required String targetLanguage,
    required String text,
    required VocabularySourceType sourceType,
    required String sourceId,
    MediaLocator? mediaLocator,
    EbookLocator? ebookLocator,
    DateTime? now,
  }) async {
    if (mediaLocator == null && ebookLocator == null) {
      throw ArgumentError('mediaLocator or ebookLocator is required');
    }
    final at = now ?? DateTime.now();
    final normalized = normalizeWord(word);

    return _db.transaction(() async {
      final existing = await _db.vocabularyItemDao.getByWordLanguageTarget(
        word: normalized,
        language: language,
        targetLanguage: targetLanguage,
      );

      late VocabularyItem item;
      final isNewItem = existing == null;

      if (isNewItem) {
        item = await _insertNewItem(
          normalizedWord: normalized,
          language: language,
          targetLanguage: targetLanguage,
          contextsCount: 1,
          at: at,
        );
      } else {
        item = _itemFromRow(existing);
      }

      final existingContexts = await _db.vocabularyContextDao
          .getByItemAndSource(
            vocabularyItemId: item.id,
            sourceType: sourceType.wire,
            sourceId: sourceId,
          );

      final duplicate = _findDuplicateContext(
        existingContexts,
        mediaLocator: mediaLocator,
        ebookLocator: ebookLocator,
      );
      if (duplicate != null) {
        return AddVocabularyResult(
          item: item,
          context: _contextFromRow(duplicate),
          isNewContext: false,
        );
      }

      final locatorJson = encodeLocatorForDb(
        media: mediaLocator,
        ebook: ebookLocator,
      );
      final stableJson = mediaLocator != null
          ? stableLocatorJson(mediaLocator)
          : stableEbookLocatorJson(ebookLocator!);
      final contextId = enjoyVocabularyContextId(
        vocabularyItemId: item.id,
        sourceType: sourceType.wire,
        sourceId: sourceId,
        text: text,
        stableLocatorJson: stableJson,
      );
      final contextRow = VocabularyContextRow(
        id: contextId,
        vocabularyItemId: item.id,
        contextText: text,
        sourceType: sourceType.wire,
        sourceId: sourceId,
        locatorJson: locatorJson,
        explanation: null,
        syncStatus: 'local',
        serverUpdatedAt: null,
        createdAt: at,
        updatedAt: at,
      );
      await _db.vocabularyContextDao.insertRow(contextRow);
      await enqueueSync?.call(
        SyncEntityType.vocabularyContext,
        contextId,
        SyncAction.create,
      );

      if (!isNewItem) {
        final fresh = await _db.vocabularyItemDao.getById(item.id);
        if (fresh != null) {
          final updated = fresh.copyWith(
            contextsCount: fresh.contextsCount + 1,
            updatedAt: at,
          );
          await _db.vocabularyItemDao.updateRow(updated);
          await enqueueSync?.call(
            SyncEntityType.vocabularyItem,
            item.id,
            SyncAction.update,
          );
          item = _itemFromRow(updated);
        }
      }

      return AddVocabularyResult(
        item: item,
        context: _contextFromRow(contextRow),
        isNewContext: true,
        isNewItem: isNewItem,
      );
    });
  }

  Future<AddVocabularyWordResult> _addWord({
    required String word,
    required String language,
    required String targetLanguage,
    String? sentence,
    DateTime? now,
  }) async {
    if (!hasWordContent(word)) {
      throw ArgumentError.value(word, 'word', 'Cannot add an empty word');
    }
    final text = sentence?.trim() ?? '';
    if (text.isNotEmpty) {
      final sourceId = _uuid.v5(enjoyUuidNamespaceUrl, 'manual-sentence:$text');
      final result = await _addWithContext(
        word: word,
        language: language,
        targetLanguage: targetLanguage,
        text: text,
        sourceType: VocabularySourceType.ebook,
        sourceId: sourceId,
        ebookLocator: EbookLocator.manual(sourceId),
        now: now,
      );
      return AddVocabularyWordResult(
        item: result.item,
        created: result.isNewItem,
        sentenceAdded: result.isNewContext,
      );
    }
    final normalized = normalizeWord(word);
    final at = now ?? DateTime.now();
    return _db.transaction(() async {
      final existing = await _db.vocabularyItemDao.getByWordLanguageTarget(
        word: normalized,
        language: language,
        targetLanguage: targetLanguage,
      );
      if (existing != null) {
        return AddVocabularyWordResult(
          item: _itemFromRow(existing),
          created: false,
        );
      }
      final item = await _insertNewItem(
        normalizedWord: normalized,
        language: language,
        targetLanguage: targetLanguage,
        contextsCount: 0,
        at: at,
      );
      return AddVocabularyWordResult(item: item, created: true);
    });
  }

  Future<void> _deleteItem(String id) async {
    await _db.transaction(() async {
      await _db.vocabularyReviewDao.deleteByItemId(id);
      await _db.vocabularyContextDao.deleteByItemId(id);
      await _db.vocabularyItemDao.deleteById(id);
      await enqueueSync?.call(
        SyncEntityType.vocabularyItem,
        id,
        SyncAction.delete,
      );
    });
  }

  Future<({VocabularyCtaKind kind, VocabularyItem? item})> _resolveCtaState({
    required String word,
    required String language,
    required String targetLanguage,
    required VocabularySourceType sourceType,
    required String sourceId,
    required MediaLocator mediaLocator,
  }) async {
    final normalized = normalizeWord(word);
    if (normalized.isEmpty) {
      return (kind: VocabularyCtaKind.notInBook, item: null);
    }
    final item = await findByWord(
      word: normalized,
      language: language,
      targetLanguage: targetLanguage,
    );
    if (item == null) {
      return (kind: VocabularyCtaKind.notInBook, item: null);
    }
    final existing = await _db.vocabularyContextDao.getByItemAndSource(
      vocabularyItemId: item.id,
      sourceType: sourceType.wire,
      sourceId: sourceId,
    );
    final dup = _findDuplicateContext(existing, mediaLocator: mediaLocator);
    if (dup != null) {
      return (kind: VocabularyCtaKind.alreadyInVocabulary, item: item);
    }
    return (kind: VocabularyCtaKind.addContext, item: item);
  }

  /// Inserts a fresh item with the new-item defaults (web `createItem`) and
  /// queues its upload. The caller holds the surrounding transaction.
  Future<VocabularyItem> _insertNewItem({
    required String normalizedWord,
    required String language,
    required String targetLanguage,
    required int contextsCount,
    required DateTime at,
  }) async {
    final id = enjoyVocabularyItemId(
      normalizedWord: normalizedWord,
      language: language,
      targetLanguage: targetLanguage,
    );
    final row = VocabularyItemRow(
      id: id,
      word: normalizedWord,
      language: language,
      targetLanguage: targetLanguage,
      status: VocabularyStatus.new_.wire,
      easeFactor: kDefaultEaseFactor,
      interval: 0,
      nextReviewAt: newItemNextReviewAt(at),
      reviewsCount: 0,
      lastReviewedAt: null,
      contextsCount: contextsCount,
      explanation: null,
      syncStatus: 'local',
      serverUpdatedAt: null,
      createdAt: at,
      updatedAt: at,
    );
    await _db.vocabularyItemDao.insertRow(row);
    await enqueueSync?.call(
      SyncEntityType.vocabularyItem,
      id,
      SyncAction.create,
    );
    return _itemFromRow(row);
  }
}
