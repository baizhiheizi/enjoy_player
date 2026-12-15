/// Pure timing helpers for assessment karaoke + word clips.
///
/// Azure Speech stores [AzureWordAssessment.offset] / [duration] as
/// 100-nanosecond ticks (not milliseconds).
library;

import 'package:azure_speech/azure_speech.dart';

/// Converts Azure 100-nanosecond ticks to whole milliseconds.
int azureTicksToMs(int ticks) {
  if (ticks <= 0) return 0;
  return (ticks / 10000).round();
}

/// Whether [word] has a usable take interval for clip playback / karaoke.
///
/// Omissions and zero-duration words are not clip-eligible.
bool isWordClipUsable(AzureWordAssessment word) {
  if (word.duration <= 0) return false;
  final err = word.pronunciationAssessment.errorType;
  if (err == 'Omission') return false;
  return true;
}

typedef _TimedAssessmentWord = ({int index, int startMs, int endMs});

final class _AssessmentWordTable {
  const _AssessmentWordTable({required this.entries, required this.disjoint});

  final List<_TimedAssessmentWord> entries;
  final bool disjoint;
}

final Expando<_AssessmentWordTable> _wordTableMemo =
    Expando<_AssessmentWordTable>('assessmentWordTable');

_AssessmentWordTable _tableFor(List<AzureWordAssessment> words) {
  final cached = _wordTableMemo[words];
  if (cached != null) return cached;
  final entries = <_TimedAssessmentWord>[];
  var disjoint = true;
  var prevEnd = 0;
  for (var i = 0; i < words.length; i++) {
    final w = words[i];
    if (!isWordClipUsable(w)) continue;
    final start = azureTicksToMs(w.offset);
    final end = start + azureTicksToMs(w.duration);
    if (end <= start) continue;
    if (entries.isNotEmpty && start < prevEnd) {
      disjoint = false;
    }
    prevEnd = end;
    entries.add((index: i, startMs: start, endMs: end));
  }
  final table = _AssessmentWordTable(entries: entries, disjoint: disjoint);
  _wordTableMemo[words] = table;
  return table;
}

/// Index of the timed word whose interval contains [positionMs], or null.
///
/// Skips words that are not [isWordClipUsable]. When [positionMs] falls in a
/// gap between usable words, returns null (no invented current word).
int? activeWordIndex(List<AzureWordAssessment> words, int positionMs) {
  if (positionMs < 0 || words.isEmpty) return null;
  final table = _tableFor(words);
  final entries = table.entries;
  if (entries.isEmpty) return null;

  if (table.disjoint) {
    var lo = 0;
    var hi = entries.length - 1;
    while (lo <= hi) {
      final mid = (lo + hi) >> 1;
      final e = entries[mid];
      if (positionMs < e.startMs) {
        hi = mid - 1;
      } else if (positionMs >= e.endMs) {
        lo = mid + 1;
      } else {
        return e.index;
      }
    }
    return null;
  }

  for (final e in entries) {
    if (positionMs >= e.startMs && positionMs < e.endMs) {
      return e.index;
    }
  }
  return null;
}

/// Start/end [Duration] for a word clip, or null when unusable.
({Duration start, Duration end})? wordClipBounds(AzureWordAssessment word) {
  if (!isWordClipUsable(word)) return null;
  final startMs = azureTicksToMs(word.offset);
  final endMs = startMs + azureTicksToMs(word.duration);
  if (endMs <= startMs) return null;
  return (
    start: Duration(milliseconds: startMs),
    end: Duration(milliseconds: endMs),
  );
}
