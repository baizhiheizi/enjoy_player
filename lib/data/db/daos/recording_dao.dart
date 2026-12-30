import 'package:drift/drift.dart';
import 'package:enjoy_player/core/utils/stream_distinct.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/bulk_pk_rows_mixin.dart';
import 'package:enjoy_player/data/db/tables/recordings.dart';
import 'package:flutter/foundation.dart';

part 'recording_dao.g.dart';

typedef RecordingTiming = ({
  int referenceStart,
  int referenceDuration,
  DateTime createdAt,
});

@DriftAccessor(tables: [Recordings])
class RecordingDao extends DatabaseAccessor<AppDatabase>
    with _$RecordingDaoMixin, BulkPkRowsMixin<AppDatabase, RecordingRow> {
  RecordingDao(super.db);

  @override
  TableInfo<Table, RecordingRow> get bulkPkTable => recordings;

  @override
  String Function(RecordingRow row) get bulkPkRowId =>
      (row) => row.id;

  Stream<List<RecordingRow>> watchByTarget(
    String targetType,
    String targetId,
  ) =>
      (select(recordings)
            ..where(
              (t) =>
                  t.targetType.equals(targetType) & t.targetId.equals(targetId),
            )
            ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
          .watch()
          .distinctBy(listEquals);

  Stream<List<RecordingTiming>> watchTimingsByTarget(
    String targetType,
    String targetId,
  ) {
    final query = selectOnly(recordings)
      ..addColumns([
        recordings.referenceStart,
        recordings.referenceDuration,
        recordings.createdAt,
      ])
      ..where(
        recordings.targetType.equals(targetType) &
            recordings.targetId.equals(targetId),
      )
      ..orderBy([OrderingTerm.desc(recordings.createdAt)]);
    return query
        .watch()
        .map(
          (rows) => [
            for (final row in rows)
              (
                referenceStart: row.read(recordings.referenceStart)!,
                referenceDuration: row.read(recordings.referenceDuration)!,
                createdAt: row.read(recordings.createdAt)!,
              ),
          ],
        )
        .distinctBy(listEquals);
  }

  SimpleSelectStatement<$RecordingsTable, RecordingRow> _selectByEchoRegion({
    required String targetType,
    required String targetId,
    required String language,
    required int echoStartMs,
    required int echoEndMs,
  }) => select(recordings)
    ..where((t) {
      final recordingEnd = t.referenceStart + t.referenceDuration;
      return t.targetType.equals(targetType) &
          t.targetId.equals(targetId) &
          t.language.equals(language) &
          t.referenceStart.isSmallerThanValue(echoEndMs) &
          recordingEnd.isBiggerThanValue(echoStartMs);
    })
    ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]);

  Stream<List<RecordingRow>> watchByEchoRegion({
    required String targetType,
    required String targetId,
    required String language,
    required int echoStartMs,
    required int echoEndMs,
  }) => _selectByEchoRegion(
    targetType: targetType,
    targetId: targetId,
    language: language,
    echoStartMs: echoStartMs,
    echoEndMs: echoEndMs,
  ).watch().distinctBy(listEquals);

  Future<List<RecordingRow>> listByEchoRegion({
    required String targetType,
    required String targetId,
    required String language,
    required int echoStartMs,
    required int echoEndMs,
  }) => _selectByEchoRegion(
    targetType: targetType,
    targetId: targetId,
    language: language,
    echoStartMs: echoStartMs,
    echoEndMs: echoEndMs,
  ).get();

  Future<List<RecordingRow>> listRecordingsForTarget({
    required String targetType,
    required String targetId,
  }) =>
      (select(recordings)
            ..where(
              (t) =>
                  t.targetType.equals(targetType) & t.targetId.equals(targetId),
            )
            ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
          .get();

  Future<RecordingRow?> getById(String id) =>
      (select(recordings)..where((t) => t.id.equals(id))).getSingleOrNull();

  Future<List<RecordingRow>> listRecentScored({int limit = 50}) =>
      (select(recordings)
            ..where((t) => t.pronunciationScore.isNotNull())
            ..orderBy([
              (t) => OrderingTerm.asc(t.pronunciationScore),
              (t) => OrderingTerm.desc(t.createdAt),
            ])
            ..limit(limit))
          .get();

  Future<void> insertRow(RecordingRow row) =>
      into(recordings).insert(row, mode: InsertMode.insertOrReplace);

  Future<void> updateAssessment({
    required String id,
    required int? pronunciationScore,
    required String? assessmentJson,
    required DateTime updatedAt,
  }) => (update(recordings)..where((t) => t.id.equals(id))).write(
    RecordingsCompanion(
      pronunciationScore: Value(pronunciationScore),
      assessmentJson: Value(assessmentJson),
      updatedAt: Value(updatedAt),
      syncStatus: const Value('local'),
    ),
  );

  Future<void> deleteId(String id) =>
      (delete(recordings)..where((t) => t.id.equals(id))).go();
}
