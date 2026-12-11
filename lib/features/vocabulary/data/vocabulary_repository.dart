/// Local vocabulary repository (Drift DAOs + SRS) with optional cloud sync
/// enqueue (ADR-0054). Review audits are never enqueued.
///
/// This file is the API surface: the class declaration with every public
/// member plus the module-private helpers shared by the part files. All
/// behavior lives in private part extensions on [VocabularyRepository]
/// (`_VocabularyRepositoryEntries`, `_VocabularyRepositoryReview`,
/// `_VocabularyRepositoryQueries`, `_VocabularyRepositoryMappers`); every
/// public member forwards to its extension body so fakes can override any
/// part of the surface.
library;

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import 'package:enjoy_player/core/ids/enjoy_ids.dart';
import 'package:enjoy_player/core/utils/list_equality.dart';
import 'package:enjoy_player/core/utils/stream_distinct.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_cta_state.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_locator_json.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_models.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_normalize.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_srs.dart';

part 'vocabulary_repository_entries.dart';
part 'vocabulary_repository_mappers.dart';
part 'vocabulary_repository_queries.dart';
part 'vocabulary_repository_review.dart';

// ignore: prefer_const_constructors — Uuid() has no const constructor
final Uuid _uuid = Uuid();

class VocabularyRepository {
  VocabularyRepository(this._db, {this.enqueueSync});

  final AppDatabase _db;

  /// Optional cloud sync enqueue (ADR-0054). Null in unit tests.
  final SyncEnqueueFn? enqueueSync;

  Future<AddVocabularyResult> addWithContext({
    required String word,
    required String language,
    required String targetLanguage,
    required String text,
    required VocabularySourceType sourceType,
    required String sourceId,
    MediaLocator? mediaLocator,
    EbookLocator? ebookLocator,
    DateTime? now,
  }) => _addWithContext(
    word: word,
    language: language,
    targetLanguage: targetLanguage,
    text: text,
    sourceType: sourceType,
    sourceId: sourceId,
    mediaLocator: mediaLocator,
    ebookLocator: ebookLocator,
    now: now,
  );

  /// Manual entry (web `addWord`): saves [word] with no context.
  ///
  /// A book that already holds the word for the `(language, targetLanguage)`
  /// pair is left untouched and reported with `created: false`.
  ///
  /// Throws [ArgumentError] when [word] fails [hasWordContent].
  Future<AddVocabularyWordResult> addWord({
    required String word,
    required String language,
    required String targetLanguage,
    DateTime? now,
  }) => _addWord(
    word: word,
    language: language,
    targetLanguage: targetLanguage,
    now: now,
  );

  Future<void> deleteItem(String id) => _deleteItem(id);

  Future<VocabularyItem?> markReviewed({
    required String itemId,
    required VocabularyRating rating,
    DateTime? now,
  }) => _markReviewed(itemId: itemId, rating: rating, now: now);

  /// Restores the pre-image from the latest audit row for [itemId].
  ///
  /// Returns the restored item, or `null` if there was nothing to undo.
  Future<VocabularyItem?> undoLatestReview(String itemId) =>
      _undoLatestReview(itemId);

  Future<VocabularyItem?> getItem(String id) => _getItem(id);

  /// Persists dictionary JSON on the item. Does not change SRS fields.
  Future<VocabularyItem?> updateItemExplanation({
    required String itemId,
    required String? explanation,
    DateTime? now,
  }) => _updateItemExplanation(
    itemId: itemId,
    explanation: explanation,
    now: now,
  );

  /// Persists contextual-translation JSON on one context. Sibling contexts unchanged.
  Future<VocabularyContext?> updateContextExplanation({
    required String contextId,
    required String? explanation,
    DateTime? now,
  }) => _updateContextExplanation(
    contextId: contextId,
    explanation: explanation,
    now: now,
  );

  Future<VocabularyItem?> findByWord({
    required String word,
    required String language,
    required String targetLanguage,
  }) => _findByWord(
    word: word,
    language: language,
    targetLanguage: targetLanguage,
  );

  Future<List<VocabularyContext>> getContextsForItem(String itemId) =>
      _getContextsForItem(itemId);

  /// Earliest context sentence per item id, in one bulk read.
  ///
  /// Items with no context are absent from the result map.
  Future<Map<String, String>> firstContextTextsForItems(
    Iterable<String> itemIds,
  ) => _firstContextTextsForItems(itemIds);

  /// Contexts for many items in one bulk read (issue #827 B1/B2 — replaces
  /// per-item [getContextsForItem] loops in Anki export and review-session
  /// start). Each list is ordered by `createdAt` ascending — this method is
  /// the single owner of that ordering. Items with no contexts are absent
  /// from the result map.
  Future<Map<String, List<VocabularyContext>>> getContextsForItems(
    Iterable<String> itemIds,
  ) => _getContextsForItems(itemIds);

  Future<List<VocabularyItem>> listDue({DateTime? now}) => _listDue(now: now);

  Future<List<VocabularyItem>> listAll() => _listAll();

  /// Rows for one [VocabularyStatus], in [listAll] order — the session-start
  /// pushdown for review mode `byStatus`.
  Future<List<VocabularyItem>> listByStatus(VocabularyStatus status) =>
      _listByStatus(status);

  /// Rows for one source [language], in [listAll] order — the session-start
  /// pushdown for review mode `byLanguage`.
  Future<List<VocabularyItem>> listByLanguage(String language) =>
      _listByLanguage(language);

  Stream<List<VocabularyItem>> watchAll() => _watchAll();

  Stream<int> watchDueCount() => _watchDueCount();

  /// Resolves lookup CTA kind for [word] + language pair + media locator.
  Future<({VocabularyCtaKind kind, VocabularyItem? item})> resolveCtaState({
    required String word,
    required String language,
    required String targetLanguage,
    required VocabularySourceType sourceType,
    required String sourceId,
    required MediaLocator mediaLocator,
  }) => _resolveCtaState(
    word: word,
    language: language,
    targetLanguage: targetLanguage,
    sourceType: sourceType,
    sourceId: sourceId,
    mediaLocator: mediaLocator,
  );
}
