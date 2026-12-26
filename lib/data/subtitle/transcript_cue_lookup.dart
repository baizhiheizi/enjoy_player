/// Active-cue lookup policies for decoded [TranscriptLine] tracks.
///
/// The UI highlight policy ([transcriptActiveIndex]) and the transport policy
/// ([indexOfActiveLine]) share one binary-search core instead of drifting.
library;

import 'dart:typed_data';

import 'package:enjoy_player/data/subtitle/transcript_line.dart';

/// Active cue index for [t] in seconds — the **UI highlight policy**:
/// the largest index whose cue starts at or before [t] (binary search).
///
/// Assumes [lines] are ordered by [TranscriptLine.startSeconds] (normal
/// transcript order). In a gap or past the last cue this still returns the
/// preceding cue so the highlight persists instead of blinking out.
int transcriptActiveIndex(List<TranscriptLine> lines, double t) {
  if (lines.isEmpty) return -1;

  var lo = 0;
  var hi = lines.length - 1;
  var rightmost = -1;
  while (lo <= hi) {
    final mid = (lo + hi) ~/ 2;
    final s = lines[mid].startSeconds;
    if (s <= t) {
      rightmost = mid;
      lo = mid + 1;
    } else {
      hi = mid - 1;
    }
  }

  return rightmost;
}

typedef _ActiveLineIndexEntry = ({
  int length,
  bool sorted,
  Float64List prefixMaxEnd,
});

final Expando<_ActiveLineIndexEntry> _activeLineIndexMemo =
    Expando<_ActiveLineIndexEntry>('activeLineIndexMemo');

_ActiveLineIndexEntry _activeLineIndexFor(List<TranscriptLine> lines) {
  final cached = _activeLineIndexMemo[lines];
  if (cached != null && cached.length == lines.length) return cached;
  final prefixMaxEnd = Float64List(lines.length);
  var sorted = true;
  var maxEnd = double.negativeInfinity;
  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];
    if (i > 0 && line.startSeconds < lines[i - 1].startSeconds) {
      sorted = false;
    }
    final end = line.endSeconds;
    if (end > maxEnd) maxEnd = end;
    prefixMaxEnd[i] = maxEnd;
  }
  final entry = (
    length: lines.length,
    sorted: sorted,
    prefixMaxEnd: prefixMaxEnd,
  );
  _activeLineIndexMemo[lines] = entry;
  return entry;
}

/// Active cue index for [t] in seconds — the **transport policy**:
/// the first cue that strictly contains [t] (`start <= t < end`), falling
/// back to the highlight policy's rightmost-start cue.
///
/// Used by line navigation / echo activation (`PlayerInteractions`), where
/// containment-first matters for overlapping cues: the earliest containing
/// cue is the one a user tapping at [t] means to replay.
int indexOfActiveLine(List<TranscriptLine> lines, double t) {
  if (lines.isEmpty) return -1;
  final indexEntry = _activeLineIndexFor(lines);
  if (!indexEntry.sorted) {
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (t >= line.startSeconds && t < line.endSeconds) {
        return i;
      }
    }
    return transcriptActiveIndex(lines, t);
  }

  final rightmost = transcriptActiveIndex(lines, t);
  if (rightmost < 0) return -1;
  final prefixMaxEnd = indexEntry.prefixMaxEnd;
  if (rightmost == 0 || prefixMaxEnd[rightmost - 1] <= t) return rightmost;
  var lo = 0;
  var hi = rightmost - 1;
  while (lo < hi) {
    final mid = (lo + hi) ~/ 2;
    if (prefixMaxEnd[mid] <= t) {
      lo = mid + 1;
    } else {
      hi = mid;
    }
  }
  return lo;
}
