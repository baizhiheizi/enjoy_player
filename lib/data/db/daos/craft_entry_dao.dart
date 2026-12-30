import 'package:drift/drift.dart';
import 'package:enjoy_player/core/utils/stream_distinct.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/bulk_pk_rows_mixin.dart';
import 'package:enjoy_player/data/db/tables/craft_entries.dart';
import 'package:flutter/foundation.dart';

part 'craft_entry_dao.g.dart';

/// Projected [CraftEntries] row without the five JSON blob columns
/// (`highlights_json`, `audio_variants_json`, `alignment_json`,
/// `last_assessment_json`, `context_ref_json`).
final class CraftEntrySummary {
  const CraftEntrySummary({
    required this.id,
    required this.inputKind,
    required this.inputMode,
    required this.sourceText,
    required this.rawSourceText,
    required this.contextNote,
    required this.reRewriteWaiverAvailable,
    required this.sourceLanguage,
    required this.targetLanguage,
    required this.nativeLanguage,
    required this.naturalText,
    required this.conciseText,
    required this.formalText,
    required this.activeVariant,
    required this.tip,
    required this.voice,
    required this.bestPronunciationScore,
    required this.practiceCount,
    required this.lastAssessmentVariant,
    required this.lastTakePath,
    required this.hasHighlights,
    required this.hasAudioVariants,
    required this.hasAlignment,
    required this.hasAssessment,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String inputKind;
  final String inputMode;
  final String sourceText;
  final String? rawSourceText;
  final String? contextNote;
  final bool reRewriteWaiverAvailable;
  final String? sourceLanguage;
  final String targetLanguage;
  final String? nativeLanguage;
  final String naturalText;
  final String conciseText;
  final String formalText;
  final String activeVariant;
  final String? tip;
  final String? voice;
  final double? bestPronunciationScore;
  final int practiceCount;
  final String? lastAssessmentVariant;
  final String? lastTakePath;
  final bool hasHighlights;
  final bool hasAudioVariants;
  final bool hasAlignment;
  final bool hasAssessment;
  final DateTime createdAt;
  final DateTime updatedAt;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CraftEntrySummary &&
          other.id == id &&
          other.inputKind == inputKind &&
          other.inputMode == inputMode &&
          other.sourceText == sourceText &&
          other.rawSourceText == rawSourceText &&
          other.contextNote == contextNote &&
          other.reRewriteWaiverAvailable == reRewriteWaiverAvailable &&
          other.sourceLanguage == sourceLanguage &&
          other.targetLanguage == targetLanguage &&
          other.nativeLanguage == nativeLanguage &&
          other.naturalText == naturalText &&
          other.conciseText == conciseText &&
          other.formalText == formalText &&
          other.activeVariant == activeVariant &&
          other.tip == tip &&
          other.voice == voice &&
          other.bestPronunciationScore == bestPronunciationScore &&
          other.practiceCount == practiceCount &&
          other.lastAssessmentVariant == lastAssessmentVariant &&
          other.lastTakePath == lastTakePath &&
          other.hasHighlights == hasHighlights &&
          other.hasAudioVariants == hasAudioVariants &&
          other.hasAlignment == hasAlignment &&
          other.hasAssessment == hasAssessment &&
          other.createdAt == createdAt &&
          other.updatedAt == updatedAt;

  @override
  int get hashCode => Object.hashAll([
    id,
    inputKind,
    inputMode,
    sourceText,
    rawSourceText,
    contextNote,
    reRewriteWaiverAvailable,
    sourceLanguage,
    targetLanguage,
    nativeLanguage,
    naturalText,
    conciseText,
    formalText,
    activeVariant,
    tip,
    voice,
    bestPronunciationScore,
    practiceCount,
    lastAssessmentVariant,
    lastTakePath,
    hasHighlights,
    hasAudioVariants,
    hasAlignment,
    hasAssessment,
    createdAt,
    updatedAt,
  ]);
}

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

  static const _hasHighlightsExpr = CustomExpression<int>(
    "CASE WHEN highlights_json IS NOT NULL AND TRIM(highlights_json) NOT IN ('', '[]') THEN 1 ELSE 0 END",
  );
  static const _hasAudioVariantsExpr = CustomExpression<int>(
    "CASE WHEN audio_variants_json IS NOT NULL AND TRIM(audio_variants_json) NOT IN ('', '{}') THEN 1 ELSE 0 END",
  );
  static const _hasAlignmentExpr = CustomExpression<int>(
    "CASE WHEN alignment_json IS NOT NULL AND TRIM(alignment_json) != '' THEN 1 ELSE 0 END",
  );
  static const _hasAssessmentExpr = CustomExpression<int>(
    "CASE WHEN last_assessment_json IS NOT NULL AND TRIM(last_assessment_json) != '' THEN 1 ELSE 0 END",
  );

  /// Watches active entries without transferring the five JSON blob columns.
  Stream<List<CraftEntrySummary>> watchActiveEntrySummaries() {
    final query = selectOnly(craftEntries)
      ..addColumns([
        craftEntries.id,
        craftEntries.inputKind,
        craftEntries.inputMode,
        craftEntries.sourceText,
        craftEntries.rawSourceText,
        craftEntries.contextNote,
        craftEntries.reRewriteWaiverAvailable,
        craftEntries.sourceLanguage,
        craftEntries.targetLanguage,
        craftEntries.nativeLanguage,
        craftEntries.naturalText,
        craftEntries.conciseText,
        craftEntries.formalText,
        craftEntries.activeVariant,
        craftEntries.tip,
        craftEntries.voice,
        craftEntries.bestPronunciationScore,
        craftEntries.practiceCount,
        craftEntries.lastAssessmentVariant,
        craftEntries.lastTakePath,
        craftEntries.createdAt,
        craftEntries.updatedAt,
        _hasHighlightsExpr,
        _hasAudioVariantsExpr,
        _hasAlignmentExpr,
        _hasAssessmentExpr,
      ])
      ..where(craftEntries.deletedAt.isNull())
      ..orderBy([OrderingTerm.desc(craftEntries.createdAt)]);
    return query
        .watch()
        .map(
          (rows) => [
            for (final row in rows)
              CraftEntrySummary(
                id: row.read(craftEntries.id)!,
                inputKind: row.read(craftEntries.inputKind)!,
                inputMode: row.read(craftEntries.inputMode)!,
                sourceText: row.read(craftEntries.sourceText)!,
                rawSourceText: row.read(craftEntries.rawSourceText),
                contextNote: row.read(craftEntries.contextNote),
                reRewriteWaiverAvailable: row.read(
                  craftEntries.reRewriteWaiverAvailable,
                )!,
                sourceLanguage: row.read(craftEntries.sourceLanguage),
                targetLanguage: row.read(craftEntries.targetLanguage)!,
                nativeLanguage: row.read(craftEntries.nativeLanguage),
                naturalText: row.read(craftEntries.naturalText)!,
                conciseText: row.read(craftEntries.conciseText)!,
                formalText: row.read(craftEntries.formalText)!,
                activeVariant: row.read(craftEntries.activeVariant)!,
                tip: row.read(craftEntries.tip),
                voice: row.read(craftEntries.voice),
                bestPronunciationScore: row.read(
                  craftEntries.bestPronunciationScore,
                ),
                practiceCount: row.read(craftEntries.practiceCount)!,
                lastAssessmentVariant: row.read(
                  craftEntries.lastAssessmentVariant,
                ),
                lastTakePath: row.read(craftEntries.lastTakePath),
                hasHighlights: row.read(_hasHighlightsExpr) == 1,
                hasAudioVariants: row.read(_hasAudioVariantsExpr) == 1,
                hasAlignment: row.read(_hasAlignmentExpr) == 1,
                hasAssessment: row.read(_hasAssessmentExpr) == 1,
                createdAt: row.read(craftEntries.createdAt)!,
                updatedAt: row.read(craftEntries.updatedAt)!,
              ),
          ],
        )
        .distinctBy(listEquals);
  }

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
