/// Pure selector for the Home "Today's 5 minutes" v1 practice queue.
library;

import 'dart:convert';

import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/sample/domain/starter_sample.dart';

const int kTodayFiveTotalTarget = 5;
const int kTodayFiveYesterdayTarget = 2;
const int kTodayFiveFreshTarget = 2;
const int kTodayFiveRecentWindowDays = 7;
const double kTodayFiveStruggleScoreCeiling = 85.0;

enum TodayFiveSlotKind { yesterday, struggle, fresh, sampleFallback }

enum TodayFiveSourceKind {
  craftEntry,
  vocabularyContext;

  String get wireName => switch (this) {
    TodayFiveSourceKind.craftEntry => 'craft_entry',
    TodayFiveSourceKind.vocabularyContext => 'vocabulary_context',
  };
}

enum TodayFivePracticeMode { speaking, listenOnly }

enum TodayFiveOutcome { pending, completed, skipped, listened }

final class TodayFiveItem {
  const TodayFiveItem({
    required this.id,
    required this.slot,
    required this.text,
    this.secondaryText,
    this.sourceLabel,
    this.score,
    this.mediaId,
    this.startSec,
    this.endSec,
    this.craftEntryId,
    this.isSample = false,
    this.blindRecallEligible = false,
    this.reusableChunk,
    this.sourceKind,
    this.outcome = TodayFiveOutcome.pending,
  });

  final String id;
  final TodayFiveSlotKind slot;
  final String text;
  final String? secondaryText;
  final String? sourceLabel;
  final double? score;
  final String? mediaId;
  final double? startSec;
  final double? endSec;
  final String? craftEntryId;
  final bool isSample;
  final bool blindRecallEligible;
  final String? reusableChunk;
  final TodayFiveSourceKind? sourceKind;
  final TodayFiveOutcome outcome;

  TodayFiveItem copyWith({TodayFiveOutcome? outcome}) => TodayFiveItem(
    id: id,
    slot: slot,
    text: text,
    secondaryText: secondaryText,
    sourceLabel: sourceLabel,
    score: score,
    mediaId: mediaId,
    startSec: startSec,
    endSec: endSec,
    craftEntryId: craftEntryId,
    isSample: isSample,
    blindRecallEligible: blindRecallEligible,
    reusableChunk: reusableChunk,
    sourceKind: sourceKind,
    outcome: outcome ?? this.outcome,
  );
}

final class TodayFivePlan {
  const TodayFivePlan({
    required this.dateKey,
    required this.items,
    required this.usedSampleFallback,
  });

  final int dateKey;
  final List<TodayFiveItem> items;
  final bool usedSampleFallback;

  bool get isEmpty => items.isEmpty;

  int countForSlot(TodayFiveSlotKind slot) {
    var count = 0;
    for (final item in items) {
      if (item.slot == slot) count++;
    }
    return count;
  }
}

final class TodayFiveSummary {
  const TodayFiveSummary({
    required this.completedCount,
    required this.listenedCount,
    required this.skippedCount,
    required this.totalCount,
    required this.elapsedSeconds,
    required this.mode,
  });

  factory TodayFiveSummary.fromItems(
    List<TodayFiveItem> items, {
    required int elapsedSeconds,
    required TodayFivePracticeMode mode,
  }) {
    var completed = 0;
    var listened = 0;
    var skipped = 0;
    for (final item in items) {
      switch (item.outcome) {
        case TodayFiveOutcome.completed:
          completed++;
        case TodayFiveOutcome.listened:
          listened++;
        case TodayFiveOutcome.skipped:
          skipped++;
        case TodayFiveOutcome.pending:
          break;
      }
    }
    return TodayFiveSummary(
      completedCount: completed,
      listenedCount: listened,
      skippedCount: skipped,
      totalCount: items.length,
      elapsedSeconds: elapsedSeconds < 0 ? 0 : elapsedSeconds,
      mode: mode,
    );
  }

  final int completedCount;
  final int listenedCount;
  final int skippedCount;
  final int totalCount;
  final int elapsedSeconds;
  final TodayFivePracticeMode mode;
}

TodayFivePlan buildTodayFivePlan({
  required DateTime now,
  required List<CraftEntryRow> craftEntries,
  required List<RecordingRow> recordings,
  required List<VocabularyContextRow> vocabularyContexts,
  StarterSampleManifest? sampleManifest,
  String localeTag = 'en-US',
}) {
  final localNow = now.toLocal();
  final todayKey = _dayKey(localNow);
  final recentDayKeys = _recentLocalDayKeys(
    localNow,
    days: kTodayFiveRecentWindowDays,
  );
  bool isRecentDate(DateTime createdAt) =>
      recentDayKeys.contains(_dayKey(createdAt.toLocal()));

  final activeCraft =
      craftEntries.where((row) => row.deletedAt == null).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  final sortedContexts = List<VocabularyContextRow>.of(vocabularyContexts)
    ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  final seenTexts = <String>{};
  final items = <TodayFiveItem>[];

  bool tryAdd(TodayFiveItem item) {
    final norm = _normalizeText(item.text);
    if (norm.isEmpty || seenTexts.contains(norm)) return false;
    seenTexts.add(norm);
    items.add(item);
    return true;
  }

  final recentCandidates = <_RecentCandidate>[
    for (final row in activeCraft)
      if (isRecentDate(row.createdAt)) _RecentCandidate.craft(row),
    for (final ctx in sortedContexts)
      if (isRecentDate(ctx.createdAt)) _RecentCandidate.context(ctx),
  ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  var yesterdayAdded = 0;
  for (final entry in recentCandidates) {
    if (yesterdayAdded >= kTodayFiveYesterdayTarget) break;
    final candidate = entry.toItem(
      slot: TodayFiveSlotKind.yesterday,
      isRecent: true,
    );
    if (candidate != null && tryAdd(candidate)) {
      yesterdayAdded++;
    }
  }

  final struggle = _pickStruggleItem(
    activeCraft: activeCraft,
    recordings: recordings,
    seenTexts: seenTexts,
  );
  if (struggle != null) {
    tryAdd(struggle);
  }

  var freshAdded = 0;
  for (final row in activeCraft) {
    if (freshAdded >= kTodayFiveFreshTarget) break;
    if (row.practiceCount != 0) continue;
    final candidate = _itemFromCraft(
      row,
      slot: TodayFiveSlotKind.fresh,
      isRecent: isRecentDate(row.createdAt),
    );
    if (candidate != null && tryAdd(candidate)) {
      freshAdded++;
    }
  }

  for (final ctx in sortedContexts) {
    if (freshAdded >= kTodayFiveFreshTarget) break;
    final candidate = _itemFromVocabularyContext(
      ctx,
      slot: TodayFiveSlotKind.fresh,
      isRecent: isRecentDate(ctx.createdAt),
    );
    if (candidate != null && tryAdd(candidate)) {
      freshAdded++;
    }
  }

  for (final row in activeCraft) {
    if (items.length >= kTodayFiveTotalTarget) break;
    final candidate = _itemFromCraft(
      row,
      slot: TodayFiveSlotKind.fresh,
      isRecent: isRecentDate(row.createdAt),
    );
    if (candidate != null) {
      tryAdd(candidate);
    }
  }

  for (final ctx in sortedContexts) {
    if (items.length >= kTodayFiveTotalTarget) break;
    final candidate = _itemFromVocabularyContext(
      ctx,
      slot: TodayFiveSlotKind.fresh,
      isRecent: isRecentDate(ctx.createdAt),
    );
    if (candidate != null) {
      tryAdd(candidate);
    }
  }

  var usedSampleFallback = false;
  if (items.length < kTodayFiveTotalTarget && sampleManifest != null) {
    for (final line in sampleManifest.lines) {
      if (items.length >= kTodayFiveTotalTarget) break;
      final chunk = line.reusableChunk.trim();
      final added = tryAdd(
        TodayFiveItem(
          id: 'sample:${line.id}',
          slot: TodayFiveSlotKind.sampleFallback,
          text: line.text,
          secondaryText: line.translationForLocale(localeTag),
          sourceLabel: chunk.isEmpty ? null : chunk,
          reusableChunk: chunk.isEmpty ? null : chunk,
          startSec: line.startSec,
          endSec: line.endSec,
          isSample: true,
        ),
      );
      if (added) {
        usedSampleFallback = true;
      }
    }
  }

  return TodayFivePlan(
    dateKey: todayKey,
    items: List.unmodifiable(items),
    usedSampleFallback: usedSampleFallback,
  );
}

TodayFiveItem? _pickStruggleItem({
  required List<CraftEntryRow> activeCraft,
  required List<RecordingRow> recordings,
  required Set<String> seenTexts,
}) {
  TodayFiveItem? bestLow;
  TodayFiveItem? bestAny;

  void consider(TodayFiveItem candidate, double score) {
    final norm = _normalizeText(candidate.text);
    if (norm.isEmpty || seenTexts.contains(norm)) return;
    if (bestAny == null || score < bestAny!.score!) {
      bestAny = candidate;
    }
    if (score < kTodayFiveStruggleScoreCeiling) {
      if (bestLow == null || score < bestLow!.score!) {
        bestLow = candidate;
      }
    }
  }

  for (final row in activeCraft) {
    final score = row.bestPronunciationScore;
    if (score == null) continue;
    final item = _itemFromCraft(
      row,
      slot: TodayFiveSlotKind.struggle,
      isRecent: false,
      scoreOverride: score,
    );
    if (item != null) {
      consider(item, score);
    }
  }

  for (final row in recordings) {
    final score = row.pronunciationScore?.toDouble();
    final text = row.referenceText.trim();
    if (score == null || text.isEmpty) continue;
    final startSec = row.referenceStart / 1000.0;
    final endSec = row.referenceDuration > 0
        ? (row.referenceStart + row.referenceDuration) / 1000.0
        : null;
    consider(
      TodayFiveItem(
        id: 'recording:${row.id}',
        slot: TodayFiveSlotKind.struggle,
        text: text,
        score: score,
        mediaId: row.targetId,
        startSec: startSec,
        endSec: endSec,
      ),
      score,
    );
  }

  return bestLow ?? bestAny;
}

final class _RecentCandidate {
  const _RecentCandidate.craft(CraftEntryRow row)
    : _craft = row,
      _context = null;

  const _RecentCandidate.context(VocabularyContextRow row)
    : _craft = null,
      _context = row;

  final CraftEntryRow? _craft;
  final VocabularyContextRow? _context;

  DateTime get createdAt => _craft?.createdAt ?? _context!.createdAt;

  TodayFiveItem? toItem({
    required TodayFiveSlotKind slot,
    required bool isRecent,
  }) {
    if (_craft case final row?) {
      return _itemFromCraft(row, slot: slot, isRecent: isRecent);
    }
    return _itemFromVocabularyContext(
      _context!,
      slot: slot,
      isRecent: isRecent,
    );
  }
}

TodayFiveItem? _itemFromCraft(
  CraftEntryRow row, {
  required TodayFiveSlotKind slot,
  required bool isRecent,
  double? scoreOverride,
}) {
  final model = CraftEntryModel.fromRow(row);
  final primary = model.activeText.trim().isNotEmpty
      ? model.activeText.trim()
      : row.sourceText.trim();
  if (primary.isEmpty) return null;
  final source = row.sourceText.trim();
  final secondary = source.isNotEmpty && source != primary ? source : null;
  final tip = row.tip?.trim();
  final reusableChunk = _readReusableChunk(model.contextRef);
  return TodayFiveItem(
    id: 'craft:${row.id}',
    slot: slot,
    text: primary,
    secondaryText: secondary,
    sourceLabel: (tip == null || tip.isEmpty) ? null : tip,
    score: scoreOverride ?? row.bestPronunciationScore,
    craftEntryId: row.id,
    reusableChunk: reusableChunk,
    sourceKind: TodayFiveSourceKind.craftEntry,
    blindRecallEligible:
        slot != TodayFiveSlotKind.struggle && isRecent && secondary != null,
  );
}

TodayFiveItem? _itemFromVocabularyContext(
  VocabularyContextRow row, {
  required TodayFiveSlotKind slot,
  required bool isRecent,
}) {
  final text = row.contextText.trim();
  if (text.isEmpty) return null;
  final rawExplanation = row.explanation?.trim();
  final explanation = (rawExplanation == null || rawExplanation.isEmpty)
      ? null
      : rawExplanation;
  String? mediaId;
  double? startSec;
  double? endSec;
  if (row.sourceType == 'Audio' || row.sourceType == 'Video') {
    mediaId = row.sourceId;
    final locator = _tryDecodeLocator(row.locatorJson);
    final startMs = locator?['startMs'] ?? locator?['start_ms'];
    final durationMs = locator?['durationMs'] ?? locator?['duration_ms'];
    if (startMs is num) {
      startSec = startMs.toDouble() / 1000.0;
      if (durationMs is num && durationMs > 0) {
        endSec = (startMs.toDouble() + durationMs.toDouble()) / 1000.0;
      }
    }
  }
  return TodayFiveItem(
    id: 'vocab:${row.id}',
    slot: slot,
    text: text,
    secondaryText: explanation,
    mediaId: mediaId,
    startSec: startSec,
    endSec: endSec,
    sourceKind: TodayFiveSourceKind.vocabularyContext,
    blindRecallEligible:
        slot != TodayFiveSlotKind.struggle && isRecent && explanation != null,
  );
}

String? _readReusableChunk(Map<String, dynamic> contextRef) {
  final raw = contextRef['reusableChunk'] ?? contextRef['reusable_chunk'];
  if (raw is! String) return null;
  final trimmed = raw.trim();
  return trimmed.isEmpty ? null : trimmed;
}

Set<int> _recentLocalDayKeys(DateTime localNow, {required int days}) => {
  for (var offset = 1; offset <= days; offset++)
    _dayKey(DateTime(localNow.year, localNow.month, localNow.day - offset)),
};

Map<String, dynamic>? _tryDecodeLocator(String raw) {
  try {
    final decoded = jsonDecode(raw);
    return decoded is Map<String, dynamic> ? decoded : null;
  } on FormatException {
    return null;
  }
}

int _dayKey(DateTime local) =>
    local.year * 10000 + local.month * 100 + local.day;

String _normalizeText(String raw) =>
    raw.trim().replaceAll(_whitespaceRegExp, ' ').toLowerCase();

final RegExp _whitespaceRegExp = RegExp(r'\s+');
