/// Shared bulk primary-key operations for sync download DAOs (issue #810 D3).
///
/// Hand-written (not a `part of` the database library, no `@DriftAccessor`),
/// so applying it to existing DAOs requires no codegen regeneration.
library;

import 'package:drift/drift.dart';

/// Provides [getManyByIds] / [upsertRows] for tables whose primary key is a
/// single `TEXT` column, collapsing the per-entity copies behind one
/// implementation.
///
/// Implementations supply the table and the typed row-id accessor only: the
/// primary-key column is derived from the table's `$primaryKey` (a
/// non-singleton key or a non-`TEXT` column fails the cast loudly), and the
/// conflict mode defaults to [InsertMode.insertOrReplace] — drift documents
/// `InsertMode.replace` as identical, so the vocabulary DAOs' former
/// `replace` override is gone.
mixin BulkPkRowsMixin<DB extends GeneratedDatabase, R extends Insertable<R>>
    on DatabaseAccessor<DB> {
  /// Table read by [getManyByIds] and written by [upsertRows].
  TableInfo<Table, R> get bulkPkTable;

  /// Primary key of a row, used to key the [getManyByIds] result map.
  String Function(R row) get bulkPkRowId;

  /// Conflict mode [upsertRows] applies, matching the DAO's single-row write.
  InsertMode get bulkPkInsertMode => InsertMode.insertOrReplace;

  /// Primary-key column driving the `WHERE id IN (…)` filter.
  late final GeneratedColumn<String> bulkPkColumn =
      bulkPkTable.$primaryKey.single as GeneratedColumn<String>;

  static const int maxIdsPerQuery = 900;

  late final GeneratedColumn<String> _syncStatusColumn =
      bulkPkTable.columnsByName['sync_status']! as GeneratedColumn<String>;

  late final GeneratedColumn<DateTime> _serverUpdatedAtColumn =
      bulkPkTable.columnsByName['server_updated_at']!
          as GeneratedColumn<DateTime>;

  late final GeneratedColumn<DateTime> _updatedAtColumn =
      bulkPkTable.columnsByName['updated_at']! as GeneratedColumn<DateTime>;

  /// Bulk-fetches rows by primary key in `WHERE id IN (…)` queries chunked at [maxIdsPerQuery].
  /// Ids with no row are absent from the map; empty input is a no-op.
  Future<Map<String, R>> getManyByIds(Iterable<String> ids) async {
    final values = ids.toList();
    if (values.isEmpty) return const {};
    if (values.length <= maxIdsPerQuery) {
      final rows = await (select(
        bulkPkTable,
      )..where((_) => bulkPkColumn.isIn(values))).get();
      return {for (final row in rows) bulkPkRowId(row): row};
    }
    final result = <String, R>{};
    for (var i = 0; i < values.length; i += maxIdsPerQuery) {
      final end = (i + maxIdsPerQuery) > values.length
          ? values.length
          : i + maxIdsPerQuery;
      final chunk = values.sublist(i, end);
      final rows = await (select(
        bulkPkTable,
      )..where((_) => bulkPkColumn.isIn(chunk))).get();
      for (final row in rows) {
        result[bulkPkRowId(row)] = row;
      }
    }
    return result;
  }

  /// Batch upserts [rows] in one Drift `batch` (single transaction + COMMIT).
  /// Empty input is a no-op.
  Future<void> upsertRows(List<R> rows) async {
    if (rows.isEmpty) return;
    await batch((b) {
      b.insertAll(bulkPkTable, rows, mode: bulkPkInsertMode);
    });
  }

  /// Deletes all rows whose primary key is in [ids], chunked at [maxIdsPerQuery].
  Future<void> deleteManyByIds(Iterable<String> ids) async {
    final values = ids.toList();
    if (values.isEmpty) return;
    if (values.length <= maxIdsPerQuery) {
      await (delete(bulkPkTable)..where((_) => bulkPkColumn.isIn(values))).go();
      return;
    }
    await batch((b) {
      for (var i = 0; i < values.length; i += maxIdsPerQuery) {
        final end = (i + maxIdsPerQuery) > values.length
            ? values.length
            : i + maxIdsPerQuery;
        final chunk = values.sublist(i, end);
        b.deleteWhere(bulkPkTable, (_) => bulkPkColumn.isIn(chunk));
      }
    });
  }

  /// Flips `sync_status` to `'pending'` in place without reading or rewriting row blobs.
  Future<bool> markSyncPending(String id) async {
    final affected =
        await (update(
          bulkPkTable,
        )..where((_) => bulkPkColumn.equals(id))).write(
          RawValuesInsertable({
            _syncStatusColumn.name: const Variable<String>('pending'),
          }),
        );
    return affected > 0;
  }

  /// Marks [id] synced with [serverUpdatedAt] and optional [extraColumns] without rewriting row blobs.
  Future<bool> markSyncedFields(
    String id,
    DateTime serverUpdatedAt, {
    DateTime? expectedUpdatedAt,
    bool requirePending = false,
    Expression<bool>? extraWhere,
    Map<String, Expression> extraColumns = const {},
  }) async {
    final affected =
        await (update(bulkPkTable)..where((_) {
              Expression<bool> predicate = bulkPkColumn.equals(id);
              if (expectedUpdatedAt != null) {
                predicate =
                    predicate & _updatedAtColumn.equals(expectedUpdatedAt);
              }
              if (requirePending) {
                predicate = predicate & _syncStatusColumn.equals('pending');
              }
              if (extraWhere != null) {
                predicate = predicate & extraWhere;
              }
              return predicate;
            }))
            .write(
              RawValuesInsertable({
                _syncStatusColumn.name: const Variable<String>('synced'),
                _serverUpdatedAtColumn.name: Variable<DateTime>(
                  serverUpdatedAt,
                ),
                _updatedAtColumn.name: Variable<DateTime>(serverUpdatedAt),
                ...extraColumns,
              }),
            );
    return affected > 0;
  }
}
