/// Result models for bilingual subtitle detection and splitting.
library;

import 'package:enjoy_player/data/subtitle/transcript_line.dart';

const int kBilingualPairToleranceMs = 250;

class BilingualCuePair {
  const BilingualCuePair({
    required this.startMs,
    required this.durationMs,
    required this.primary,
    required this.secondary,
  });

  final int startMs;
  final int durationMs;
  final String primary;
  final String secondary;
}

class BilingualSplitResult {
  const BilingualSplitResult({
    required this.isBilingual,
    required this.primaryLines,
    required this.secondaryLines,
    required this.bilingualCueCount,
    required this.candidateCueCount,
    this.detectedPrimaryLanguage,
    this.detectedSecondaryLanguage,
  });

  final bool isBilingual;
  final List<TranscriptLine> primaryLines;
  final List<TranscriptLine> secondaryLines;
  final int bilingualCueCount;
  final int candidateCueCount;
  final String? detectedPrimaryLanguage;
  final String? detectedSecondaryLanguage;

  double get bilingualCueRatio =>
      candidateCueCount == 0 ? 0 : bilingualCueCount / candidateCueCount;

  List<BilingualCuePair> samplePairs({int limit = 3}) {
    if (limit <= 0 || primaryLines.isEmpty || secondaryLines.isEmpty) {
      return const [];
    }
    final exactByWindow = <(int, int), List<int>>{};
    for (var j = 0; j < secondaryLines.length; j++) {
      final line = secondaryLines[j];
      if (line.text.trim().isEmpty) continue;
      exactByWindow
          .putIfAbsent((line.startMs, line.durationMs), () => [])
          .add(j);
    }
    final used = List<bool>.filled(secondaryLines.length, false);
    final pairs = <BilingualCuePair>[];
    for (final primary in primaryLines) {
      if (pairs.length >= limit) break;
      if (primary.text.trim().isEmpty) continue;
      int? matchIdx;
      final bucket = exactByWindow[(primary.startMs, primary.durationMs)];
      if (bucket != null) {
        while (bucket.isNotEmpty) {
          final candidateIdx = bucket.removeAt(0);
          if (!used[candidateIdx]) {
            matchIdx = candidateIdx;
            break;
          }
        }
      }
      if (matchIdx == null) {
        final primaryEnd = primary.startMs + primary.durationMs;
        for (var j = 0; j < secondaryLines.length; j++) {
          if (used[j]) continue;
          final secondary = secondaryLines[j];
          if (secondary.text.trim().isEmpty) continue;
          final startDelta = secondary.startMs - primary.startMs;
          if (startDelta > kBilingualPairToleranceMs) break;
          if (startDelta.abs() <= kBilingualPairToleranceMs &&
              ((secondary.startMs + secondary.durationMs) - primaryEnd).abs() <=
                  kBilingualPairToleranceMs) {
            matchIdx = j;
            break;
          }
        }
      }
      if (matchIdx == null) continue;
      used[matchIdx] = true;
      pairs.add(
        BilingualCuePair(
          startMs: primary.startMs,
          durationMs: primary.durationMs,
          primary: primary.text,
          secondary: secondaryLines[matchIdx].text,
        ),
      );
    }
    return pairs;
  }

  BilingualSplitResult swapped() => BilingualSplitResult(
    isBilingual: isBilingual,
    primaryLines: secondaryLines,
    secondaryLines: primaryLines,
    bilingualCueCount: bilingualCueCount,
    candidateCueCount: candidateCueCount,
    detectedPrimaryLanguage: detectedSecondaryLanguage,
    detectedSecondaryLanguage: detectedPrimaryLanguage,
  );
}
