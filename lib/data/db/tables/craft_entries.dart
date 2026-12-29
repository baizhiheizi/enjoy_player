/// Drift table: craft_entries (Craft 2.0 cloud-synced quick expression entries).
library;

import 'package:drift/drift.dart';

import 'sync_metadata.dart';

@TableIndex(name: 'idx_craft_entries_created_at', columns: {#createdAt})
@TableIndex(name: 'idx_craft_entries_updated_at', columns: {#updatedAt})
@TableIndex(name: 'idx_craft_entries_deleted_at', columns: {#deletedAt})
@TableIndex(
  name: 'idx_craft_entries_deleted_created',
  columns: {
    #deletedAt,
    IndexedColumn(#createdAt, orderBy: OrderingMode.desc),
  },
)
@DataClassName('CraftEntryRow')
class CraftEntries extends Table with SyncMetadataColumns {
  @override
  String get tableName => 'craft_entries';

  TextColumn get id => text()();
  TextColumn get inputKind => text().withDefault(const Constant('text'))();
  TextColumn get inputMode =>
      text().withDefault(const Constant('native_or_mixed'))();
  TextColumn get sourceText => text()();
  TextColumn get rawSourceText => text().nullable()();
  TextColumn get contextNote => text().nullable()();
  BoolColumn get reRewriteWaiverAvailable =>
      boolean().withDefault(const Constant(false))();
  TextColumn get sourceLanguage => text().nullable()();
  TextColumn get targetLanguage => text()();
  TextColumn get nativeLanguage => text().nullable()();
  TextColumn get naturalText => text().withDefault(const Constant(''))();
  TextColumn get conciseText => text().withDefault(const Constant(''))();
  TextColumn get formalText => text().withDefault(const Constant(''))();
  TextColumn get activeVariant =>
      text().withDefault(const Constant('natural'))();
  TextColumn get highlightsJson => text().withDefault(const Constant('[]'))();
  TextColumn get tip => text().nullable()();
  TextColumn get voice => text().nullable()();
  TextColumn get audioVariantsJson =>
      text().withDefault(const Constant('{}'))();
  TextColumn get alignmentJson => text().nullable()();
  RealColumn get bestPronunciationScore => real().nullable()();
  IntColumn get practiceCount => integer().withDefault(const Constant(0))();
  TextColumn get lastAssessmentJson => text().nullable()();
  TextColumn get lastAssessmentVariant => text().nullable()();
  TextColumn get lastTakePath => text().nullable()();
  TextColumn get contextRefJson => text().withDefault(const Constant('{}'))();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
