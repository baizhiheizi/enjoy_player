import 'package:drift/drift.dart';
import 'package:enjoy_player/core/utils/stream_distinct.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/tables/echo_sessions.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

part 'echo_session_dao.g.dart';

@DriftAccessor(tables: [EchoSessions])
class EchoSessionDao extends DatabaseAccessor<AppDatabase>
    with _$EchoSessionDaoMixin {
  EchoSessionDao(super.db);

  static const Uuid _uuid = Uuid();

  EchoSessionRow _newSession({
    required String targetType,
    required String targetId,
    String language = 'und',
    String? transcriptId,
    String? secondaryTranscriptId,
  }) {
    final now = DateTime.now();
    return EchoSessionRow(
      id: _uuid.v4(),
      targetType: targetType,
      targetId: targetId,
      language: language,
      currentTimeMs: 0,
      playbackRate: 1,
      volume: 1,
      echoStartMs: null,
      echoEndMs: null,
      transcriptId: transcriptId,
      secondaryTranscriptId: secondaryTranscriptId,
      recordingsCount: 0,
      recordingsDurationMs: 0,
      lastRecordingAt: null,
      currentSegmentIndex: -1,
      echoActive: false,
      echoStartLine: -1,
      echoEndLine: -1,
      blurActive: false,
      startedAt: now,
      lastActiveAt: now,
      completedAt: null,
      syncStatus: null,
      serverUpdatedAt: null,
      createdAt: now,
      updatedAt: now,
    );
  }

  Future<EchoSessionRow> getOrCreateLatestForTarget(
    String targetType,
    String targetId,
  ) async {
    final existing = await getLatestForTarget(targetType, targetId);
    if (existing != null) return existing;
    final row = _newSession(targetType: targetType, targetId: targetId);
    await into(echoSessions).insert(row);
    return row;
  }

  Future<EchoSessionRow?> getLatestForTarget(
    String targetType,
    String targetId,
  ) =>
      (select(echoSessions)
            ..where(
              (t) =>
                  t.targetType.equals(targetType) & t.targetId.equals(targetId),
            )
            ..orderBy([(t) => OrderingTerm.desc(t.lastActiveAt)])
            ..limit(1))
          .getSingleOrNull();

  Stream<EchoSessionRow?> watchLatestForTarget(
    String targetType,
    String targetId,
  ) =>
      (select(echoSessions)
            ..where(
              (t) =>
                  t.targetType.equals(targetType) & t.targetId.equals(targetId),
            )
            ..orderBy([(t) => OrderingTerm.desc(t.lastActiveAt)])
            ..limit(1))
          .watch()
          .map((rows) => rows.isEmpty ? null : rows.first)
          .distinct();

  /// Watches only the active transcript ids for one target, so a playback
  /// clock write does not hand the full session row to transcript consumers.
  Stream<({String? transcriptId, String? secondaryTranscriptId})?>
  watchActiveTranscriptIds(String targetType, String targetId) {
    final query = selectOnly(echoSessions)
      ..addColumns([
        echoSessions.transcriptId,
        echoSessions.secondaryTranscriptId,
      ])
      ..where(
        echoSessions.targetType.equals(targetType) &
            echoSessions.targetId.equals(targetId),
      )
      ..orderBy([OrderingTerm.desc(echoSessions.lastActiveAt)])
      ..limit(1);
    return query.watchSingleOrNull().map((row) {
      if (row == null) return null;
      return (
        transcriptId: row.read(echoSessions.transcriptId),
        secondaryTranscriptId: row.read(echoSessions.secondaryTranscriptId),
      );
    }).distinct();
  }

  Future<void> upsert(EchoSessionRow row) =>
      into(echoSessions).insert(row, onConflict: DoUpdate((_) => row));

  Future<void> updatePrimaryTranscriptForTarget(
    String targetType,
    String targetId,
    String? transcriptId,
  ) => _upsertTranscriptForTarget(
    targetType,
    targetId,
    primary: true,
    transcriptId: transcriptId,
  );

  Future<void> updateSecondaryTranscriptForTarget(
    String targetType,
    String targetId,
    String? secondaryTranscriptId,
  ) => _upsertTranscriptForTarget(
    targetType,
    targetId,
    primary: false,
    transcriptId: secondaryTranscriptId,
  );

  Future<void> _upsertTranscriptForTarget(
    String targetType,
    String targetId, {
    required bool primary,
    String? transcriptId,
  }) async {
    final latest = await getLatestForTarget(targetType, targetId);
    if (latest == null) {
      await into(echoSessions).insert(
        _newSession(
          targetType: targetType,
          targetId: targetId,
          transcriptId: primary ? transcriptId : null,
          secondaryTranscriptId: primary ? null : transcriptId,
        ),
      );
      return;
    }
    await (update(echoSessions)..where((t) => t.id.equals(latest.id))).write(
      EchoSessionsCompanion(
        transcriptId: primary ? Value(transcriptId) : const Value.absent(),
        secondaryTranscriptId: primary
            ? const Value.absent()
            : Value(transcriptId),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  /// Most recently active sessions across all targets (Home Continue lookback).
  Future<List<EchoSessionRow>> listRecentByLastActiveAt({int limit = 20}) {
    return (select(echoSessions)
          ..orderBy([(t) => OrderingTerm.desc(t.lastActiveAt)])
          ..limit(limit))
        .get();
  }

  /// Watch counterpart of [listRecentByLastActiveAt].
  Stream<List<EchoSessionRow>> watchRecentByLastActiveAt({int limit = 20}) {
    return (select(echoSessions)
          ..orderBy([(t) => OrderingTerm.desc(t.lastActiveAt)])
          ..limit(limit))
        .watch()
        .distinctBy(listEquals);
  }

  Future<void> deleteForTarget(String targetType, String targetId) =>
      (delete(echoSessions)..where(
            (t) =>
                t.targetType.equals(targetType) & t.targetId.equals(targetId),
          ))
          .go();

  Future<({int sessionCount, int recordingsDurationMs})> practiceTotals() {
    return customSelect(
          'SELECT COUNT(*) AS c, COALESCE(SUM(recordings_duration_ms), 0) AS d '
          'FROM echo_sessions',
          readsFrom: {echoSessions},
        )
        .map(
          (row) => (
            sessionCount: row.read<int>('c'),
            recordingsDurationMs: row.read<int>('d'),
          ),
        )
        .getSingle();
  }
}
