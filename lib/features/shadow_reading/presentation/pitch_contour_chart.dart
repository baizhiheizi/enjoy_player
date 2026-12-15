/// Pitch + amplitude chart for an echo region: the reference as a translucent
/// original-blue band, the take as a you-violet line, both on a semitone axis
/// fitted to the voiced range, over a quiet amplitude envelope.
library;

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/echo_region_analysis.dart';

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

class PitchContourVisibility {
  const PitchContourVisibility({
    this.showWaveform = true,
    this.showReference = true,
    this.showUser = true,
  });

  final bool showWaveform;
  final bool showReference;
  final bool showUser;

  PitchContourVisibility copyWith({
    bool? showWaveform,
    bool? showReference,
    bool? showUser,
  }) {
    return PitchContourVisibility(
      showWaveform: showWaveform ?? this.showWaveform,
      showReference: showReference ?? this.showReference,
      showUser: showUser ?? this.showUser,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PitchContourVisibility &&
          runtimeType == other.runtimeType &&
          showWaveform == other.showWaveform &&
          showReference == other.showReference &&
          showUser == other.showUser;

  @override
  int get hashCode => Object.hash(showWaveform, showReference, showUser);
}

class PitchContourChart extends StatelessWidget {
  const PitchContourChart({
    required this.points,
    required this.referenceColor,
    required this.userColor,
    this.visibility = const PitchContourVisibility(),
    this.progress,
    this.progressListenable,
    this.progressColor,
    super.key,
  });

  final List<EchoRegionSeriesPoint> points;
  final Color referenceColor;
  final Color userColor;
  final PitchContourVisibility visibility;

  /// Optional playback progress within segment `0..1`.
  final double? progress;

  /// Reactive playback progress `0..1` that repaints only the cursor overlay.
  final ValueListenable<double?>? progressListenable;

  /// When null, resolved from [ThemeData.colorScheme] in [build].
  final Color? progressColor;

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) {
      return const SizedBox.shrink();
    }
    final resolvedProgressColor =
        progressColor ??
        Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.55);
    return LayoutBuilder(
      builder: (context, c) {
        final h = math.max(120.0, c.maxHeight.isFinite ? c.maxHeight : 180.0);
        return SizedBox(
          height: h,
          width: double.infinity,
          child: RepaintBoundary(
            child: CustomPaint(
              painter: _StaticPitchContourPainter(
                points: points,
                referenceColor: referenceColor,
                userColor: userColor,
                visibility: visibility,
              ),
              foregroundPainter: _PitchProgressPainter(
                progress: progress,
                progressListenable: progressListenable,
                progressColor: resolvedProgressColor,
              ),
            ),
          ),
        );
      },
    );
  }
}

typedef PitchContourRuns = ({
  List<List<(double, double)>> reference,
  List<List<(double, double)>> user,
});

class _PitchRunsCache {
  List<List<(double, double)>>? reference;
  List<List<(double, double)>>? user;
}

/// Runs memoized per series on the merged points list.
///
/// Weak keys: an entry dies with the list it was derived from, so no
/// eviction policy is needed. The merged series is never mutated after
/// construction, so a cached run stays valid for the list's lifetime.
final Expando<_PitchRunsCache> _pitchRunsByPoints = Expando<_PitchRunsCache>(
  'pitchContourRuns',
);

@visibleForTesting
int pitchContourRunsDerivationCount = 0;

/// Voiced contour runs for [points], one entry per series.
///
/// The runs are memoized on the list's identity, so a playback tick that
/// repaints the chart with the same series re-uses them instead of
/// re-deriving them; a series is derived only once it is visible. The list
/// must not be mutated after construction — the merged-series memo owns the
/// instance.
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

/// Splits a series into voiced runs: a run ends at a time gap wider than
/// [kPitchContourMaxGapSec], so pauses never get bridged by a straight line.
/// Runs shorter than [kPitchContourMinRunSec] are dropped, octave errors
/// are folded toward the median pitch, and each run is median-filtered
/// (5 points) to remove single-frame spikes.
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

class _StaticPitchContourPainter extends CustomPainter {
  _StaticPitchContourPainter({
    required this.points,
    required this.referenceColor,
    required this.userColor,
    required this.visibility,
  }) : _waveformPaint = Paint()..color = referenceColor.withValues(alpha: 0.12),
       _refPaint = Paint()
         ..color = referenceColor
         ..strokeWidth = 9
         ..style = PaintingStyle.stroke
         ..strokeCap = StrokeCap.round
         ..strokeJoin = StrokeJoin.round,
       _userPaint = Paint()
         ..color = userColor
         ..strokeWidth = 3
         ..style = PaintingStyle.stroke
         ..strokeCap = StrokeCap.round
         ..strokeJoin = StrokeJoin.round;

  final List<EchoRegionSeriesPoint> points;
  final Color referenceColor;
  final Color userColor;
  final PitchContourVisibility visibility;
  final Paint _waveformPaint;
  final Paint _refPaint;
  final Paint _userPaint;

  Size? _cachedSize;
  Path? _cachedEnvelopePath;
  List<Path>? _cachedRefPaths;
  List<Path>? _cachedUserPaths;

  void _ensureGeometry(Size size) {
    if (_cachedSize == size &&
        _cachedRefPaths != null &&
        _cachedUserPaths != null) {
      return;
    }
    _cachedSize = size;
    final maxT = points.last.t;
    if (maxT <= 0) {
      _cachedEnvelopePath = null;
      _cachedRefPaths = const [];
      _cachedUserPaths = const [];
      return;
    }

    final runs = pitchContourRuns(
      points,
      showReference: visibility.showReference,
      showUser: visibility.showUser,
    );
    final refRuns = runs.reference;
    final userRuns = runs.user;

    var lo = double.infinity;
    var hi = double.negativeInfinity;
    for (final run in refRuns) {
      for (final (_, st) in run) {
        if (st < lo) lo = st;
        if (st > hi) hi = st;
      }
    }
    for (final run in userRuns) {
      for (final (_, st) in run) {
        if (st < lo) lo = st;
        if (st > hi) hi = st;
      }
    }
    if (!lo.isFinite) {
      lo = 0;
      hi = 1;
    }
    final span = math.max(hi - lo, kPitchContourMinSpanSemitones);
    final mid = (lo + hi) / 2;
    lo = mid - span * 0.6;
    hi = mid + span * 0.6;
    final stSpan = hi - lo;

    final chart = Rect.fromLTWH(0, 10, size.width, size.height - 20);
    double x(double t) => chart.left + (t / maxT) * chart.width;
    double y(double st) =>
        chart.bottom - ((st - lo) / stSpan).clamp(0.0, 1.0) * chart.height;

    if (visibility.showWaveform) {
      final envelope = Path()..moveTo(chart.left, chart.bottom);
      for (final p in points) {
        final amp = math.max(
          visibility.showReference ? p.ampRef : 0.0,
          visibility.showUser ? p.ampUser : 0.0,
        );
        envelope.lineTo(x(p.t), chart.bottom - amp * chart.height * 0.22);
      }
      envelope
        ..lineTo(chart.right, chart.bottom)
        ..close();
      _cachedEnvelopePath = envelope;
    } else {
      _cachedEnvelopePath = null;
    }

    List<Path> buildPaths(List<List<(double, double)>> list) {
      return [
        for (final run in list)
          () {
            final path = Path()..moveTo(x(run.first.$1), y(run.first.$2));
            if (run.length == 1) {
              path.lineTo(x(run.first.$1) + 0.5, y(run.first.$2));
            }
            for (var i = 1; i < run.length; i++) {
              final (t, st) = run[i];
              path.lineTo(x(t), y(st));
            }
            return path;
          }(),
      ];
    }

    _cachedRefPaths = buildPaths(refRuns);
    _cachedUserPaths = buildPaths(userRuns);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;
    _ensureGeometry(size);
    final envelope = _cachedEnvelopePath;
    if (envelope != null) {
      canvas.drawPath(envelope, _waveformPaint);
    }
    for (final path in _cachedRefPaths!) {
      canvas.drawPath(path, _refPaint);
    }
    for (final path in _cachedUserPaths!) {
      canvas.drawPath(path, _userPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _StaticPitchContourPainter oldDelegate) {
    return !listEquals(oldDelegate.points, points) ||
        oldDelegate.visibility != visibility ||
        oldDelegate.referenceColor != referenceColor ||
        oldDelegate.userColor != userColor;
  }
}

class _PitchProgressPainter extends CustomPainter {
  _PitchProgressPainter({
    required this.progress,
    required this.progressListenable,
    required this.progressColor,
  }) : _paint = Paint()
         ..color = progressColor
         ..strokeWidth = 1.2,
       super(repaint: progressListenable);

  final double? progress;
  final ValueListenable<double?>? progressListenable;
  final Color progressColor;
  final Paint _paint;

  @override
  void paint(Canvas canvas, Size size) {
    final prog = progressListenable?.value ?? progress;
    if (prog == null || prog < 0 || prog > 1) return;
    final chartTop = 10.0;
    final chartBottom = size.height - 10.0;
    if (chartBottom <= chartTop) return;
    final px = prog * size.width;
    canvas.drawLine(Offset(px, chartTop), Offset(px, chartBottom), _paint);
  }

  @override
  bool shouldRepaint(covariant _PitchProgressPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.progressListenable != progressListenable ||
        oldDelegate.progressColor != progressColor;
  }
}
