/// Pure timeline rebase for multi-select highlight clips saved to the library.
library;

import 'package:enjoy_player/data/subtitle/transcript_line.dart';
import 'package:meta/meta.dart';

@immutable
final class HighlightClipSourceCue {
  const HighlightClipSourceCue({
    required this.startMs,
    required this.endMs,
    required this.text,
    this.translation,
  });

  final int startMs;
  final int endMs;
  final String text;
  final String? translation;
}

@immutable
final class ClipAudioRange {
  const ClipAudioRange({required this.startMs, required this.endMs});

  final int startMs;
  final int endMs;

  int get durationMs => endMs - startMs;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ClipAudioRange &&
          other.startMs == startMs &&
          other.endMs == endMs;

  @override
  int get hashCode => Object.hash(startMs, endMs);
}

@immutable
final class HighlightClipPlan {
  const HighlightClipPlan({
    required this.audioRanges,
    required this.primaryLines,
    required this.secondaryLines,
    required this.combinedPrimaryText,
    required this.combinedBilingualText,
    required this.totalDurationMs,
  });

  final List<ClipAudioRange> audioRanges;
  final List<TranscriptLine> primaryLines;
  final List<TranscriptLine> secondaryLines;
  final String combinedPrimaryText;
  final String combinedBilingualText;
  final int totalDurationMs;
}

final class _MergedCue {
  _MergedCue({
    required this.startMs,
    required this.endMs,
    required this.primaryParts,
    required this.translationParts,
  });

  final int startMs;
  int endMs;
  final List<String> primaryParts;
  final List<String> translationParts;
}

/// Orders valid [cues] by start time, merges overlapping or contiguous ranges
/// so audio is never duplicated, and rebases primary and optional translation
/// tracks onto a cumulative `0 ms` clip timeline.
HighlightClipPlan buildHighlightClipPlan(List<HighlightClipSourceCue> cues) {
  final valid =
      [
        for (final cue in cues)
          if (cue.endMs > cue.startMs && cue.startMs >= 0) cue,
      ]..sort((a, b) {
        final startCmp = a.startMs.compareTo(b.startMs);
        if (startCmp != 0) return startCmp;
        return a.endMs.compareTo(b.endMs);
      });

  if (valid.isEmpty) {
    return const HighlightClipPlan(
      audioRanges: [],
      primaryLines: [],
      secondaryLines: [],
      combinedPrimaryText: '',
      combinedBilingualText: '',
      totalDurationMs: 0,
    );
  }

  final merged = <_MergedCue>[];
  for (final cue in valid) {
    final cleanText = cue.text.trim();
    final cleanTranslation = cue.translation?.trim() ?? '';
    if (merged.isNotEmpty && cue.startMs <= merged.last.endMs) {
      final current = merged.last;
      if (cue.endMs > current.endMs) current.endMs = cue.endMs;
      if (cleanText.isNotEmpty &&
          (current.primaryParts.isEmpty ||
              current.primaryParts.last != cleanText)) {
        current.primaryParts.add(cleanText);
      }
      if (cleanTranslation.isNotEmpty &&
          (current.translationParts.isEmpty ||
              current.translationParts.last != cleanTranslation)) {
        current.translationParts.add(cleanTranslation);
      }
      continue;
    }
    merged.add(
      _MergedCue(
        startMs: cue.startMs,
        endMs: cue.endMs,
        primaryParts: [if (cleanText.isNotEmpty) cleanText],
        translationParts: [if (cleanTranslation.isNotEmpty) cleanTranslation],
      ),
    );
  }

  final audioRanges = <ClipAudioRange>[];
  final primaryLines = <TranscriptLine>[];
  final secondaryLines = <TranscriptLine>[];
  final primarySummary = <String>[];
  final bilingualSummary = <String>[];
  var cursorMs = 0;

  for (final item in merged) {
    final durationMs = item.endMs - item.startMs;
    if (durationMs <= 0) continue;
    audioRanges.add(ClipAudioRange(startMs: item.startMs, endMs: item.endMs));
    final primaryText = item.primaryParts.join(' ');
    final translationText = item.translationParts.join(' ');
    if (primaryText.isNotEmpty) {
      primaryLines.add(
        TranscriptLine(
          text: primaryText,
          startMs: cursorMs,
          durationMs: durationMs,
        ),
      );
      primarySummary.add(primaryText);
      bilingualSummary.add(
        translationText.isNotEmpty
            ? '$primaryText\n$translationText'
            : primaryText,
      );
    }
    if (translationText.isNotEmpty) {
      secondaryLines.add(
        TranscriptLine(
          text: translationText,
          startMs: cursorMs,
          durationMs: durationMs,
        ),
      );
    }
    cursorMs += durationMs;
  }

  return HighlightClipPlan(
    audioRanges: List.unmodifiable(audioRanges),
    primaryLines: List.unmodifiable(primaryLines),
    secondaryLines: List.unmodifiable(secondaryLines),
    combinedPrimaryText: primarySummary.join('\n'),
    combinedBilingualText: bilingualSummary.join('\n\n'),
    totalDurationMs: cursorMs,
  );
}
