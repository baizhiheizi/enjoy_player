/// Voiced pitch-contour run derivation, octave folding, and median filtering.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:enjoy_player/features/shadow_reading/domain/echo_region_analysis.dart';
import 'package:meta/meta.dart';

/// Voiced points further apart than this start a new contour run; shorter
/// detection dropouts inside a word are bridged.
const double kPitchContourMaxGapSec = 0.25;

/// Points further than this from the series' median pitch are octave errors
/// (the detector locked onto a half or double frequency) and are folded back
/// by 12 semitones.
const double kPitchContourOctaveFoldSemitones = 9;

/// Runs shorter than this are detection noise and are not drawn.
const double kPitchContourMinRunSec = 0.06;

/// Smallest vertical range of the chart, so a monotone line stays flat-ish
/// instead of being stretched to full height.
const double kPitchContourMinSpanSemitones = 8;

typedef PitchContourRuns = ({
  List<List<(double, double)>> reference,
  List<List<(double, double)>> user,
});

class _PitchRunsCache {
  List<List<(double, double)>>? reference;
  List<List<(double, double)>>? user;
}

final Expando<_PitchRunsCache> _pitchRunsByPoints = Expando<_PitchRunsCache>(
  'pitchContourRuns',
);

@visibleForTesting
int pitchContourRunsDerivationCount = 0;

/// Voiced contour runs for [points], memoized per list identity.
PitchContourRuns pitchContourRuns(
  List<EchoRegionSeriesPoint> points, {
  required bool showReference,
  required bool showUser,
}) {
  final cache = _pitchRunsByPoints[points] ??= _PitchRunsCache();
  final reference = showReference
      ? (cache.reference ??= _derivePitchRuns(points, (p) => p.pitchRefHz))
      : const <List<(double, double)>>[];
  final user = showUser
      ? (cache.user ??= _derivePitchRuns(points, (p) => p.pitchUserHz))
      : const <List<(double, double)>>[];
  return (reference: reference, user: user);
}

double _pitchSemitones(double hz) => 12 * math.log(hz) / math.ln2;

bool _pitchVoiced(double? hz) => hz != null && hz.isFinite && hz > 0;

List<(double, double)> _medianFilterRun(List<(double, double)> run) {
  if (run.length < 5) return run;
  final scratch = Float64List(5);
  final out = List<(double, double)>.filled(run.length, (0, 0));
  for (var i = 0; i < run.length; i++) {
    final lo = math.max(0, i - 2);
    final hi = math.min(run.length - 1, i + 2);
    final count = hi - lo + 1;
    for (var k = 0; k < count; k++) {
      final v = run[lo + k].$2;
      var pos = k;
      while (pos > 0 && scratch[pos - 1] > v) {
        scratch[pos] = scratch[pos - 1];
        pos--;
      }
      scratch[pos] = v;
    }
    out[i] = (run[i].$1, scratch[(hi - lo) ~/ 2]);
  }
  return out;
}

List<List<(double, double)>> _derivePitchRuns(
  List<EchoRegionSeriesPoint> points,
  double? Function(EchoRegionSeriesPoint) hz,
) {
  pitchContourRunsDerivationCount++;
  final raw = <List<(double, double)>>[];
  List<(double, double)>? current;
  double? lastT;
  for (final p in points) {
    final v = hz(p);
    if (!_pitchVoiced(v)) continue;
    if (current == null ||
        (lastT != null && p.t - lastT > kPitchContourMaxGapSec)) {
      current = [];
      raw.add(current);
    }
    current.add((p.t, _pitchSemitones(v!)));
    lastT = p.t;
  }
  final kept = [
    for (final run in raw)
      if (run.last.$1 - run.first.$1 >= kPitchContourMinRunSec) run,
  ];
  final all = [
    for (final run in kept)
      for (final (_, st) in run) st,
  ]..sort();
  if (all.isEmpty) return const [];
  final center = all[all.length ~/ 2];
  double fold(double st) {
    var v = st;
    while (v - center > kPitchContourOctaveFoldSemitones) {
      v -= 12;
    }
    while (center - v > kPitchContourOctaveFoldSemitones) {
      v += 12;
    }
    return v;
  }

  return [
    for (final run in kept)
      _medianFilterRun([for (final (t, st) in run) (t, fold(st))]),
  ];
}
