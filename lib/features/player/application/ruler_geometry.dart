/// Static geometry for the Duet sentence ruler.
library;

import 'package:enjoy_player/core/echo/echo_state.dart';
import 'package:enjoy_player/domain/transcript_line.dart';
import 'package:flutter/foundation.dart' show listEquals;

typedef RulerHighlightSpan = ({double start, double end});

class RulerGeometry {
  const RulerGeometry({
    required this.durationSec,
    required this.lineStartFractions,
    required this.practicedLineIndexes,
    required this.loopStart,
    required this.loopEnd,
    this.highlightSpans = const [],
  });

  factory RulerGeometry.from({
    required List<TranscriptLine> lines,
    required EchoState echo,
    required Map<int, int> practicedCounts,
    required double durationSec,
    List<RulerHighlightSpan> highlightSpans = const [],
  }) {
    if (durationSec <= 0) {
      return const RulerGeometry(
        durationSec: 0,
        lineStartFractions: [],
        practicedLineIndexes: [],
        loopStart: null,
        loopEnd: null,
      );
    }
    return RulerGeometry(
      durationSec: durationSec,
      lineStartFractions: [
        for (final line in lines)
          (line.startMs / 1000 / durationSec).clamp(0.0, 1.0),
      ],
      practicedLineIndexes: [for (final entry in practicedCounts.keys) entry],
      loopStart: echo.active
          ? (echo.startTimeSeconds / durationSec).clamp(0.0, 1.0)
          : null,
      loopEnd: echo.active
          ? (echo.endTimeSeconds / durationSec).clamp(0.0, 1.0)
          : null,
      highlightSpans: highlightSpans,
    );
  }

  final double durationSec;
  final List<double> lineStartFractions;
  final List<int> practicedLineIndexes;
  final double? loopStart;
  final double? loopEnd;
  final List<RulerHighlightSpan> highlightSpans;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is RulerGeometry &&
        other.durationSec == durationSec &&
        other.loopStart == loopStart &&
        other.loopEnd == loopEnd &&
        listEquals(other.lineStartFractions, lineStartFractions) &&
        listEquals(other.practicedLineIndexes, practicedLineIndexes) &&
        listEquals(other.highlightSpans, highlightSpans);
  }

  @override
  int get hashCode => Object.hash(
    durationSec,
    loopStart,
    loopEnd,
    Object.hashAll(lineStartFractions),
    Object.hashAll(practicedLineIndexes),
    Object.hashAll(highlightSpans),
  );
}

/// Decimates normalized tick fractions to pixel x-positions separated by at
/// least [minSpacingPx], preventing 1h transcripts from overdrawing thousands
/// of overlapping 1px strokes onto a narrow ruler.
List<double> decimateRulerTickXs(
  List<double> lineStartFractions,
  double width, {
  double minSpacingPx = 2.0,
}) {
  if (lineStartFractions.isEmpty || width <= 0) return const [];
  final result = <double>[];
  var lastX = -double.infinity;
  for (final f in lineStartFractions) {
    final x = width * f;
    if (x - lastX < minSpacingPx) continue;
    lastX = x;
    result.add(x);
  }
  return result;
}
