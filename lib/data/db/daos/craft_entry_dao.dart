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
}
