/// Shared single-row writes for the `videos` / `audios` DAO pair (issue #1042).
///
/// Hand-written (not a `part of` the database library, no `@DriftAccessor`),
/// so applying it to existing DAOs requires no codegen regeneration.
library;

import 'package:drift/drift.dart';
import 'package:enjoy_player/core/application/app_language_catalog_data.dart';

/// Provides the single-row read/write methods the two media DAOs share.
///
/// Implementations supply only [mediaRowTable]; the primary key and every
/// written column resolve through Drift's `columnsByName` at first use, so a
/// column renamed on one table fails loudly here instead of silently diverging
/// between the two DAOs.
mixin MediaRowWritesMixin<DB extends GeneratedDatabase, R extends Insertable<R>>
    on DatabaseAccessor<DB> {
  /// Table read and written by every method in this mixin.
  TableInfo<Table, R> get mediaRowTable;

  /// Primary key of [mediaRowTable].
  late final GeneratedColumn<String> mediaRowId =
      mediaRowTable.$primaryKey.single as GeneratedColumn<String>;

  late final GeneratedColumn<String> _title =
      mediaRowTable.columnsByName['title']! as GeneratedColumn<String>;

  late final GeneratedColumn<String> _language =
      mediaRowTable.columnsByName['language']! as GeneratedColumn<String>;

  late final GeneratedColumn<DateTime> _updatedAt =
      mediaRowTable.columnsByName['updated_at']! as GeneratedColumn<DateTime>;

  late final GeneratedColumn<String> _localUri =
      mediaRowTable.columnsByName['local_uri']! as GeneratedColumn<String>;

  late final GeneratedColumn<Uint8List> _bookmarkData =
      mediaRowTable.columnsByName['bookmark_data']!
          as GeneratedColumn<Uint8List>;

  late final GeneratedColumn<int> _size =
      mediaRowTable.columnsByName['size']! as GeneratedColumn<int>;

  late final GeneratedColumn<int> _localMtimeMs =
      mediaRowTable.columnsByName['local_mtime_ms']! as GeneratedColumn<int>;

  late final GeneratedColumn<int> _durationSeconds =
      mediaRowTable.columnsByName['duration_seconds']! as GeneratedColumn<int>;

  Future<bool> existsById(String id) async {
    final row =
        await (selectOnly(mediaRowTable)
              ..addColumns([mediaRowId])
              ..where(mediaRowId.equals(id))
              ..limit(1))
            .map((r) => r.read(mediaRowId))
            .getSingleOrNull();
    return row != null;
  }

  Future<({bool exists, String? localUri})> readLocalUriById(String id) async {
    final row =
        await (selectOnly(mediaRowTable)
              ..addColumns([_localUri])
              ..where(mediaRowId.equals(id))
              ..limit(1))
            .getSingleOrNull();
    if (row == null) return (exists: false, localUri: null);
    return (exists: true, localUri: row.read(_localUri));
  }

  Future<R?> getById(String id) => (select(
    mediaRowTable,
  )..where((_) => mediaRowId.equals(id))).getSingleOrNull();

  Future<void> insertRow(R row) =>
      into(mediaRowTable).insert(row, mode: InsertMode.insertOrReplace);

  Future<int> updateDetails({
    required String id,
    String? title,
    String? language,
  }) {
    if (title == null && language == null) return Future<int>.value(0);
    return _write(id, {
      if (title != null) _title.name: Variable<String>(title),
      if (language != null) _language.name: Variable<String>(language),
    });
  }

  Future<int> updateLanguage({required String id, required String language}) =>
      updateDetails(id: id, language: language);

  Future<int> updateTitle({required String id, required String title}) =>
      updateDetails(id: id, title: title);

  Future<int> updateLocalFileFields({
    required String id,
    required String localUri,
    required Uint8List? bookmarkData,
    required int? size,
    required int? mtimeMs,
  }) => _write(id, {
    _localUri.name: Variable<String>(localUri),
    _bookmarkData.name: Variable<Uint8List>(bookmarkData),
    _size.name: Variable<int>(size),
    _localMtimeMs.name: Variable<int>(mtimeMs),
  });

  /// Bumps `updated_at` so Home "Recent media" can resurface the row.
  Future<int> touchUpdatedAt(String id) =>
      _write(id, const <String, Expression>{});

  /// Conditionally writes [durationSeconds] (bumping `updated_at`) **only when
  /// the stored value is still zero** — the WHERE guard makes the operation
  /// race-free: a concurrent backfill that landed first is no longer
  /// overwritten by a stale probe, and an unrelated field change between the
  /// caller's read and this write is preserved (we touch `duration_seconds`
  /// and `updated_at` only).
  ///
  /// Returns `true` when one row was patched, `false` when no row matched
  /// (unknown id) **or** the row already had a non-zero duration.
  Future<bool> setDurationIfZero(String id, int durationSeconds) async {
    final affected =
        await (update(
              mediaRowTable,
            )..where((_) => mediaRowId.equals(id) & _durationSeconds.equals(0)))
            .write(
              RawValuesInsertable({
                _durationSeconds.name: Variable<int>(durationSeconds),
                _updatedAt.name: Variable<DateTime>(DateTime.now()),
              }),
            );
    return affected == 1;
  }

  /// Conditionally writes [language] (bumping `updated_at`) **only when the
  /// stored value is still unknown** (`kInvalidLanguageTags`).
  Future<bool> setLanguageIfUnknown(String id, String language) async {
    final affected =
        await (update(mediaRowTable)..where(
              (_) =>
                  mediaRowId.equals(id) &
                  _language.trim().lower().isIn(kInvalidLanguageTags),
            ))
            .write(
              RawValuesInsertable({
                _language.name: Variable<String>(language),
                _updatedAt.name: Variable<DateTime>(DateTime.now()),
              }),
            );
    return affected == 1;
  }

  Future<int> deleteId(String id) =>
      (delete(mediaRowTable)..where((_) => mediaRowId.equals(id))).go();

  /// Whether any row's `local_uri` equals [localUri] (exact match).
  ///
  /// Uses `SELECT 1 … LIMIT 1` (EXISTS) instead of materialising full rows
  /// just to count them — paired with the per-table `idx_*_local_uri` index
  /// added in migration 16 (issue #469).
  Future<bool> existsByLocalUri(String localUri) async {
    final row =
        await (selectOnly(mediaRowTable)
              ..addColumns([mediaRowId])
              ..where(_localUri.equals(localUri))
              ..limit(1))
            .map((r) => r.read(mediaRowId))
            .getSingleOrNull();
    return row != null;
  }

  Future<int> _write(String id, Map<String, Expression> fields) {
    return (update(mediaRowTable)..where((_) => mediaRowId.equals(id))).write(
      RawValuesInsertable({
        ...fields,
        _updatedAt.name: Variable<DateTime>(DateTime.now()),
      }),
    );
  }
}
