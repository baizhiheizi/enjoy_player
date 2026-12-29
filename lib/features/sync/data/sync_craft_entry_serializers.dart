/// Craft entry sync serializers.
library;

import 'package:drift/drift.dart';

import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/sync/data/sync_wire_helpers.dart';

Map<String, dynamic> prepareForSyncCraftEntryMap(CraftEntryRow row) {
  return <String, dynamic>{
    'activeVariant': row.activeVariant,
    if (row.bestPronunciationScore != null)
      'bestPronunciationScore': row.bestPronunciationScore,
    'practiceCount': row.practiceCount,
    'sourceText': row.sourceText,
    if (row.contextNote != null) 'contextNote': row.contextNote,
  };
}

CraftEntryRow craftEntryRowFromServerJson(Map<String, dynamic> json) {
  return CraftEntryModel.fromWireJson(json).toRow(
    syncStatus: json['syncStatus'] as String? ?? 'synced',
    serverUpdatedAt: parseIsoDate(json['updatedAt'] ?? json['updated_at']),
  );
}

CraftEntryRow mergeCraftEntryLastWriteWins({
  required CraftEntryRow? local,
  required Map<String, dynamic> server,
}) {
  final serverRow = craftEntryRowFromServerJson(server);
  if (local == null) return serverRow;
  if (local.deletedAt != null && serverRow.deletedAt == null) {
    if (local.updatedAt.isAfter(serverRow.updatedAt)) return local;
  }
  final serverScore = serverRow.bestPronunciationScore;
  final localScore = local.bestPronunciationScore;
  final mergedScore = (serverScore != null && localScore != null)
      ? (serverScore >= localScore ? serverScore : localScore)
      : (serverScore ?? localScore);
  final mergedPracticeCount = serverRow.practiceCount >= local.practiceCount
      ? serverRow.practiceCount
      : local.practiceCount;
  if (local.updatedAt.isAfter(serverRow.updatedAt)) {
    return local.copyWith(
      bestPronunciationScore: Value(mergedScore),
      practiceCount: mergedPracticeCount,
    );
  }
  final localModel = CraftEntryModel.fromRow(local);
  final serverModel = CraftEntryModel.fromRow(serverRow);
  final scoredVariant =
      localModel.lastAssessmentVariant ?? localModel.activeVariant;
  final naturalTextUnchanged =
      localModel.naturalText == serverModel.naturalText;
  final variantTextUnchanged =
      localModel.textForVariant(scoredVariant) ==
      serverModel.textForVariant(scoredVariant);
  final keepAssessment =
      local.lastAssessmentJson != null && variantTextUnchanged;
  final keepTake =
      local.lastTakePath != null &&
      local.lastTakePath!.isNotEmpty &&
      variantTextUnchanged;
  return serverRow.copyWith(
    alignmentJson: Value(naturalTextUnchanged ? local.alignmentJson : null),
    lastAssessmentJson: Value(keepAssessment ? local.lastAssessmentJson : null),
    lastAssessmentVariant: Value(
      (keepAssessment || keepTake) ? local.lastAssessmentVariant : null,
    ),
    lastTakePath: Value(keepTake ? local.lastTakePath : null),
    bestPronunciationScore: Value(mergedScore),
    practiceCount: mergedPracticeCount,
  );
}
