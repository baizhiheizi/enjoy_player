/// Shared primary transcript selection rules and assignment helper.
library;

import 'package:enjoy_player/core/application/app_language_catalog.dart';
import 'package:enjoy_player/data/db/app_database.dart';

int transcriptSourcePriority(String source) {
  switch (source) {
    case 'official':
      return 0;
    case 'auto':
      return 1;
    case 'ai':
      return 2;
    case 'user':
      return 3;
    default:
      return 4;
  }
}

void sortTranscriptRows(List<TranscriptRow> rows) {
  rows.sort((a, b) {
    final pa = transcriptSourcePriority(a.source);
    final pb = transcriptSourcePriority(b.source);
    if (pa != pb) return pa.compareTo(pb);
    return a.createdAt.compareTo(b.createdAt);
  });
}

void sortTranscriptSummaries(List<TranscriptTrackSummary> summaries) {
  summaries.sort((a, b) {
    final pa = transcriptSourcePriority(a.source);
    final pb = transcriptSourcePriority(b.source);
    if (pa != pb) return pa.compareTo(pb);
    return a.createdAt.compareTo(b.createdAt);
  });
}

TranscriptRow? bestTranscriptByLanguage(
  List<TranscriptRow> rows,
  String? language,
) {
  if (language == null || language.isEmpty) return null;
  final filtered = rows
      .where((r) => matchesLanguageBroad(r.language, language))
      .toList();
  if (filtered.isEmpty) return null;
  sortTranscriptRows(filtered);
  return filtered.first;
}

bool isPrimaryTranscriptResolved(
  String? transcriptId,
  List<TranscriptRow> rows,
) {
  return transcriptId != null && rows.any((r) => r.id == transcriptId);
}

TranscriptRow? selectPrimaryTranscriptRow({
  required List<TranscriptRow> rows,
  String? currentPrimaryId,
  String? preferredTrackId,
  String? preferredLanguage,
  String? fallbackLanguage,
  bool upgradeCurrentPrimary = false,
}) {
  if (rows.isEmpty) return null;

  final preferredMatch = bestTranscriptByLanguage(rows, preferredLanguage);
  if (isPrimaryTranscriptResolved(currentPrimaryId, rows)) {
    if (upgradeCurrentPrimary &&
        preferredMatch != null &&
        preferredMatch.id != currentPrimaryId) {
      return preferredMatch;
    }
    return rows.firstWhere((r) => r.id == currentPrimaryId);
  }

  if (preferredTrackId != null) {
    for (final row in rows) {
      if (row.id == preferredTrackId) return row;
    }
  }

  final fallbackMatch = preferredMatch == null
      ? bestTranscriptByLanguage(rows, fallbackLanguage)
      : null;
  if (preferredMatch != null) return preferredMatch;
  if (fallbackMatch != null) return fallbackMatch;

  final sorted = [...rows];
  sortTranscriptRows(sorted);
  return sorted.first;
}

/// Selects and persists the session primary transcript for [mediaId].
///
/// Honors an already-resolved session primary unless
/// [canUpgradeCurrentPrimary] resolves to `true` and a track matching
/// [preferredLanguage] exists.
Future<({TranscriptRow? row, bool changed})> selectAndAssignPrimaryTranscript(
  AppDatabase db, {
  required String targetType,
  required String mediaId,
  String? preferredTrackId,
  String? preferredLanguage,
  String? fallbackLanguage,
  Future<bool> Function()? canUpgradeCurrentPrimary,
}) async {
  final rows = await db.transcriptDao.listForTarget(targetType, mediaId);
  if (rows.isEmpty) return (row: null, changed: false);

  final session = await db.echoSessionDao.getLatestForTarget(
    targetType,
    mediaId,
  );
  final currentPrimaryId = session?.transcriptId;

  var upgrade = false;
  if (canUpgradeCurrentPrimary != null &&
      isPrimaryTranscriptResolved(currentPrimaryId, rows)) {
    upgrade = await canUpgradeCurrentPrimary();
  }

  final picked = selectPrimaryTranscriptRow(
    rows: rows,
    currentPrimaryId: currentPrimaryId,
    preferredTrackId: preferredTrackId,
    preferredLanguage: preferredLanguage,
    fallbackLanguage: fallbackLanguage,
    upgradeCurrentPrimary: upgrade,
  );
  if (picked == null) return (row: null, changed: false);

  final changed = picked.id != currentPrimaryId;
  if (changed) {
    await db.echoSessionDao.updatePrimaryTranscriptForTarget(
      targetType,
      mediaId,
      picked.id,
    );
  }
  return (row: picked, changed: changed);
}
