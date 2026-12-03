import 'package:drift/drift.dart';

mixin MediaCoreColumns on Table {
  TextColumn get id => text()();
  TextColumn get provider => text().withDefault(const Constant('user'))();
  TextColumn get title => text()();
  TextColumn get description => text().nullable()();
  TextColumn get thumbnailUrl => text().nullable()();

  /// Duration in whole seconds (weapp `Video.duration`).
  IntColumn get durationSeconds => integer().withDefault(const Constant(0))();
  TextColumn get language => text().withDefault(const Constant('und'))();
  TextColumn get source => text().nullable()();

  /// Local file URI.
  TextColumn get localUri => text().nullable()();

  /// macOS security-scoped bookmark bytes for [localUri].
  BlobColumn get bookmarkData => blob().nullable()();
  TextColumn get md5 => text().nullable()();
  IntColumn get size => integer().nullable()();

  /// Last-modified ms of the linked/copied file at import or re-link time.
  /// Used for cheap open trust checks; device-local (not synced).
  IntColumn get localMtimeMs => integer().nullable()();
  TextColumn get mediaUrl => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
