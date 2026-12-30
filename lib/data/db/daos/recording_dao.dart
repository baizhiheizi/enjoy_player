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

/// Projected [Recordings] row omitting `assessment_json`.
final class RecordingSummary {
  const RecordingSummary({
    required this.id,
    required this.targetType,
    required this.targetId,
    required this.referenceStart,
    required this.referenceDuration,
    required this.referenceText,
    required this.language,
    required this.duration,
    required this.md5,
    required this.audioUrl,
    required this.pronunciationScore,
    required this.hasAssessment,
    required this.localPath,
    required this.syncStatus,
    required this.serverUpdatedAt,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String targetType;
  final String targetId;
  final int referenceStart;
  final int referenceDuration;
  final String referenceText;
  final String language;
  final int duration;
  final String? md5;
  final String? audioUrl;
  final int? pronunciationScore;
  final bool hasAssessment;
  final String? localPath;
  final String? syncStatus;
  final DateTime? serverUpdatedAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RecordingSummary &&
          other.id == id &&
          other.targetType == targetType &&
          other.targetId == targetId &&
          other.referenceStart == referenceStart &&
          other.referenceDuration == referenceDuration &&
          other.referenceText == referenceText &&
          other.language == language &&
          other.duration == duration &&
          other.md5 == md5 &&
          other.audioUrl == audioUrl &&
          other.pronunciationScore == pronunciationScore &&
          other.hasAssessment == hasAssessment &&
          other.localPath == localPath &&
          other.syncStatus == syncStatus &&
          other.serverUpdatedAt == serverUpdatedAt &&
          other.createdAt == createdAt &&
          other.updatedAt == updatedAt;

  @override
  int get hashCode => Object.hash(
    id,
    targetType,
    targetId,
    referenceStart,
    referenceDuration,
    referenceText,
    language,
    duration,
    md5,
    audioUrl,
    pronunciationScore,
    hasAssessment,
    localPath,
    syncStatus,
    serverUpdatedAt,
    createdAt,
    updatedAt,
  );
}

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

  static const _hasAssessmentExpr = CustomExpression<int>(
    "CASE WHEN assessment_json IS NOT NULL AND TRIM(assessment_json) != '' THEN 1 ELSE 0 END",
  );

  JoinedSelectStatement<HasResultSet, dynamic> _selectSummaryColumns() =>
      selectOnly(recordings)..addColumns([
        recordings.id,
        recordings.targetType,
        recordings.targetId,
        recordings.referenceStart,
        recordings.referenceDuration,
        recordings.referenceText,
        recordings.language,
        recordings.duration,
        recordings.md5,
        recordings.audioUrl,
        recordings.pronunciationScore,
        recordings.localPath,
        recordings.syncStatus,
        recordings.serverUpdatedAt,
        recordings.createdAt,
        recordings.updatedAt,
        _hasAssessmentExpr,
      ]);

  RecordingSummary _readSummary(TypedResult row) => RecordingSummary(
    id: row.read(recordings.id)!,
    targetType: row.read(recordings.targetType)!,
    targetId: row.read(recordings.targetId)!,
    referenceStart: row.read(recordings.referenceStart)!,
    referenceDuration: row.read(recordings.referenceDuration)!,
    referenceText: row.read(recordings.referenceText)!,
    language: row.read(recordings.language)!,
    duration: row.read(recordings.duration)!,
    md5: row.read(recordings.md5),
    audioUrl: row.read(recordings.audioUrl),
    pronunciationScore: row.read(recordings.pronunciationScore),
    hasAssessment: row.read(_hasAssessmentExpr) == 1,
    localPath: row.read(recordings.localPath),
    syncStatus: row.read(recordings.syncStatus),
    serverUpdatedAt: row.read(recordings.serverUpdatedAt),
    createdAt: row.read(recordings.createdAt)!,
    updatedAt: row.read(recordings.updatedAt)!,
  );

  /// Watches recording metadata for a target without streaming `assessment_json`.
  Stream<List<RecordingSummary>> watchSummariesByTarget(
    String targetType,
    String targetId,
  ) {
    final query = _selectSummaryColumns()
      ..where(
        recordings.targetType.equals(targetType) &
            recordings.targetId.equals(targetId),
      )
      ..orderBy([OrderingTerm.desc(recordings.createdAt)]);
    return query
        .watch()
        .map((rows) => [for (final row in rows) _readSummary(row)])
        .distinctBy(listEquals);
  }

  /// Watches recording metadata overlapping an echo region without streaming
  /// `assessment_json`.
  Stream<List<RecordingSummary>> watchSummariesByEchoRegion({
    required String targetType,
    required String targetId,
    required String language,
    required int echoStartMs,
    required int echoEndMs,
  }) {
    final recordingEnd =
        recordings.referenceStart + recordings.referenceDuration;
    final query = _selectSummaryColumns()
      ..where(
        recordings.targetType.equals(targetType) &
            recordings.targetId.equals(targetId) &
            recordings.language.equals(language) &
            recordings.referenceStart.isSmallerThanValue(echoEndMs) &
            recordingEnd.isBiggerThanValue(echoStartMs),
      )
      ..orderBy([OrderingTerm.desc(recordings.createdAt)]);
    return query
        .watch()
        .map((rows) => [for (final row in rows) _readSummary(row)])
        .distinctBy(listEquals);
  }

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
