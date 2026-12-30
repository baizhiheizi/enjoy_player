import 'package:drift/drift.dart';
import 'package:enjoy_player/core/utils/stream_distinct.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/bulk_pk_rows_mixin.dart';
import 'package:enjoy_player/data/db/tables/vocabulary_items.dart';
import 'package:flutter/foundation.dart';

part 'vocabulary_item_dao.g.dart';

@DriftAccessor(tables: [VocabularyItems])
class VocabularyItemDao extends DatabaseAccessor<AppDatabase>
    with
        _$VocabularyItemDaoMixin,
        BulkPkRowsMixin<AppDatabase, VocabularyItemRow> {
  VocabularyItemDao(super.db);

  static const String _dueCountSql =
      'SELECT COUNT(*) AS due FROM vocabulary_items '
      "WHERE next_review_at <= CAST(strftime('%s', 'now') AS INTEGER) "
      'AND (last_reviewed_at IS NULL OR next_review_at > last_reviewed_at)';

  @override
  TableInfo<Table, VocabularyItemRow> get bulkPkTable => vocabularyItems;

  @override
  String Function(VocabularyItemRow row) get bulkPkRowId =>
      (row) => row.id;

  Future<VocabularyItemRow?> getById(String id) => (select(
    vocabularyItems,
  )..where((t) => t.id.equals(id))).getSingleOrNull();

  Future<VocabularyItemRow?> getByWordLanguageTarget({
    required String word,
    required String language,
    required String targetLanguage,
  }) =>
      (select(vocabularyItems)..where(
            (t) =>
                t.word.equals(word) &
                t.language.equals(language) &
                t.targetLanguage.equals(targetLanguage),
          ))
          .getSingleOrNull();

  Future<void> insertRow(VocabularyItemRow row) =>
      into(vocabularyItems).insert(row);

  Future<void> updateRow(VocabularyItemRow row) =>
      into(vocabularyItems).insert(row, mode: InsertMode.replace);

  Future<int> deleteById(String id) =>
      (delete(vocabularyItems)..where((t) => t.id.equals(id))).go();

  /// Rows with [VocabularyItems.nextReviewAt] <= [now]; due predicate
  /// applied in Dart (matches web filter on `lastReviewedAt`).
  ///
  /// Ordered by rowid so the result matches the relative order of a
  /// [listAll] full scan restricted to these rows.
  Future<List<VocabularyItemRow>> listDue(DateTime now) async {
    final candidates =
        await (select(vocabularyItems)
              ..where((t) => t.nextReviewAt.isSmallerOrEqualValue(now))
              ..orderBy([(t) => OrderingTerm.asc(t.rowId)]))
            .get();
    return candidates
        .where(
          (row) =>
              row.lastReviewedAt == null ||
              row.nextReviewAt.isAfter(row.lastReviewedAt!),
        )
        .toList();
  }

  Future<List<VocabularyItemRow>> listAll() => select(vocabularyItems).get();

  /// Rows whose status wire equals [statusWire], in rowid order — the same
  /// relative order a [listAll] full scan returns for those rows.
  ///
  /// Session-start pushdown for review mode `byStatus` (where the Dart-side
  /// queue builder filters on `status` equality).
  Future<List<VocabularyItemRow>> listByStatus(String statusWire) =>
      (select(vocabularyItems)
            ..where((t) => t.status.equals(statusWire))
            ..orderBy([(t) => OrderingTerm.asc(t.rowId)]))
          .get();

  /// Rows whose source language equals [language], in rowid order (same
  /// contract as [listByStatus]).
  ///
  /// Session-start pushdown for review mode `byLanguage` (where the
  /// Dart-side queue builder filters on `language` equality).
  Future<List<VocabularyItemRow>> listByLanguage(String language) =>
      (select(vocabularyItems)
            ..where((t) => t.language.equals(language))
            ..orderBy([(t) => OrderingTerm.asc(t.rowId)]))
          .get();

  /// Number of items currently due for review, re-evaluated against the
  /// current clock on every table update.
  Stream<int> watchDueCount() {
    return customSelect(
      _dueCountSql,
      readsFrom: {vocabularyItems},
    ).watchSingle().map((row) => row.read<int>('due')).distinct();
  }

  /// One-shot count of the items due for review.
  Future<int> dueCount() async {
    final row = await customSelect(_dueCountSql).getSingle();
    return row.read<int>('due');
  }

  /// Live list without the `explanation` JSON blob (issue #810 G): every
  /// table write re-emits this stream, and the watch consumers (word list,
  /// stats, review-options preview) render list fields only. Rows read here
  /// carry `explanation: null`; fetch via [getById] / [listAll] when the
  /// payload is needed.
  Stream<List<VocabularyItemRow>> watchAll() {
    final columns = <GeneratedColumn<Object>>[
      vocabularyItems.id,
      vocabularyItems.word,
      vocabularyItems.language,
      vocabularyItems.targetLanguage,
      vocabularyItems.status,
      vocabularyItems.easeFactor,
      vocabularyItems.interval,
      vocabularyItems.nextReviewAt,
      vocabularyItems.reviewsCount,
      vocabularyItems.lastReviewedAt,
      vocabularyItems.contextsCount,
      vocabularyItems.syncStatus,
      vocabularyItems.serverUpdatedAt,
      vocabularyItems.createdAt,
      vocabularyItems.updatedAt,
    ];
    final query = selectOnly(vocabularyItems)..addColumns(columns);
    return query
        .map(
          (row) => VocabularyItemRow(
            id: row.read(vocabularyItems.id)!,
            word: row.read(vocabularyItems.word)!,
            language: row.read(vocabularyItems.language)!,
            targetLanguage: row.read(vocabularyItems.targetLanguage)!,
            status: row.read(vocabularyItems.status)!,
            easeFactor: row.read(vocabularyItems.easeFactor)!,
            interval: row.read(vocabularyItems.interval)!,
            nextReviewAt: row.read(vocabularyItems.nextReviewAt)!,
            reviewsCount: row.read(vocabularyItems.reviewsCount)!,
            lastReviewedAt: row.read(vocabularyItems.lastReviewedAt),
            contextsCount: row.read(vocabularyItems.contextsCount)!,
            explanation: null,
            syncStatus: row.read(vocabularyItems.syncStatus),
            serverUpdatedAt: row.read(vocabularyItems.serverUpdatedAt),
            createdAt: row.read(vocabularyItems.createdAt)!,
            updatedAt: row.read(vocabularyItems.updatedAt)!,
          ),
        )
        .watch()
        .distinctBy(listEquals);
  }
}
