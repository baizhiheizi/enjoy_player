part of '../app_database.dart';

@DriftAccessor(tables: [CraftEntries])
class CraftEntryDao extends DatabaseAccessor<AppDatabase>
    with _$CraftEntryDaoMixin, BulkPkRowsMixin<AppDatabase, CraftEntryRow> {
  CraftEntryDao(super.db);

  @override
  TableInfo<Table, CraftEntryRow> get bulkPkTable => craftEntries;

  @override
  String Function(CraftEntryRow row) get bulkPkRowId =>
      (row) => row.id;

  Stream<List<CraftEntryRow>> watchActiveEntries() =>
      (select(craftEntries)
            ..where((t) => t.deletedAt.isNull())
            ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
          .watch()
          .distinctBy(listEquals);

  Future<List<CraftEntryRow>> listActiveEntries() =>
      (select(craftEntries)
            ..where((t) => t.deletedAt.isNull())
            ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
          .get();

  Future<List<CraftEntryRow>> listTodayActiveEntries({DateTime? now}) {
    final current = (now ?? DateTime.now()).toLocal();
    final startOfDay = DateTime(current.year, current.month, current.day);
    return (select(craftEntries)
          ..where(
            (t) =>
                t.deletedAt.isNull() &
                t.createdAt.isBiggerOrEqualValue(startOfDay),
          )
          ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
        .get();
  }

  Future<CraftEntryRow?> getById(String id) =>
      (select(craftEntries)..where((t) => t.id.equals(id))).getSingleOrNull();

  Future<void> insertRow(CraftEntryRow row) =>
      into(craftEntries).insert(row, mode: InsertMode.insertOrReplace);

  Future<void> updateRow(CraftEntryRow row) =>
      into(craftEntries).insert(row, mode: InsertMode.insertOrReplace);

  Future<void> deleteId(String id) =>
      (delete(craftEntries)..where((t) => t.id.equals(id))).go();

  Future<void> markTombstone(String id, {DateTime? deletedAt}) async {
    final ts = deletedAt ?? DateTime.now().toUtc();
    await (update(craftEntries)..where((t) => t.id.equals(id))).write(
      CraftEntriesCompanion(
        deletedAt: Value(ts),
        updatedAt: Value(ts),
        syncStatus: const Value('pending'),
      ),
    );
  }

  Future<void> restoreTombstone(String id) async {
    final ts = DateTime.now().toUtc();
    await (update(craftEntries)..where((t) => t.id.equals(id))).write(
      CraftEntriesCompanion(
        deletedAt: const Value(null),
        updatedAt: Value(ts),
        syncStatus: const Value('pending'),
      ),
    );
  }

  Future<void> updateAlignmentJson(String id, String? alignmentJson) =>
      (update(craftEntries)..where((t) => t.id.equals(id))).write(
        CraftEntriesCompanion(alignmentJson: Value(alignmentJson)),
      );

  Future<void> updateLastAssessment(
    String id, {
    required String? assessmentJson,
    required String? assessmentVariant,
    required String? takePath,
  }) => (update(craftEntries)..where((t) => t.id.equals(id))).write(
    CraftEntriesCompanion(
      lastAssessmentJson: Value(assessmentJson),
      lastAssessmentVariant: Value(assessmentVariant),
      lastTakePath: Value(takePath),
    ),
  );

  /// Commits a Mini-Echo assessment against the current row in one UPDATE
  /// that only matches a still-live row, so a completion landing after a
  /// delete (or into another account's row set) cannot resurrect or
  /// overwrite it. Returns the number of affected rows (0 when discarded).
  Future<int> updateMiniEchoResult(
    String id, {
    required double score,
    required String? assessmentJson,
    required String? assessmentVariant,
    required String? takePath,
    required DateTime updatedAt,
  }) => customUpdate(
    'UPDATE craft_entries SET '
    'best_pronunciation_score = CASE '
    'WHEN best_pronunciation_score IS NULL OR best_pronunciation_score < ? '
    'THEN ? ELSE best_pronunciation_score END, '
    'practice_count = practice_count + 1, '
    'last_assessment_json = ?, '
    'last_assessment_variant = ?, '
    'last_take_path = ?, '
    'updated_at = ?, '
    "sync_status = 'pending' "
    'WHERE id = ? AND deleted_at IS NULL',
    variables: [
      Variable.withReal(score),
      Variable.withReal(score),
      Variable<String>(assessmentJson),
      Variable<String>(assessmentVariant),
      Variable<String>(takePath),
      Variable.withDateTime(updatedAt),
      Variable.withString(id),
    ],
    updates: {craftEntries},
  );

  Future<void> markSynced(String id, DateTime serverUpdatedAt) =>
      (update(craftEntries)..where((t) => t.id.equals(id))).write(
        CraftEntriesCompanion(
          syncStatus: const Value('synced'),
          serverUpdatedAt: Value(serverUpdatedAt),
          updatedAt: Value(serverUpdatedAt),
        ),
      );

  Future<List<CraftEntryRow>> listPendingTombstones() =>
      (select(craftEntries)..where(
            (t) =>
                t.deletedAt.isNotNull() &
                (t.lastTakePath.isNotNull() | t.syncStatus.equals('pending')),
          ))
          .get();

  Future<void> clearRetainedTake(String id) =>
      (update(craftEntries)..where((t) => t.id.equals(id))).write(
        const CraftEntriesCompanion(
          lastAssessmentJson: Value(null),
          lastAssessmentVariant: Value(null),
          lastTakePath: Value(null),
        ),
      );

  Future<List<String>> listTakePaths() async {
    final rows = await customSelect(
      'SELECT last_take_path FROM craft_entries '
      'WHERE last_take_path IS NOT NULL AND deleted_at IS NULL',
    ).get();
    return rows.map((r) => r.read<String>('last_take_path')).toList();
  }
}
