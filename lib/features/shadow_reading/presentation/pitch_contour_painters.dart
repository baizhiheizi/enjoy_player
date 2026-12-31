/// CustomPainters for [PitchContourChart]: static contour + waveform band and
/// reactive playback progress cursor.
library;

import 'dart:math' as math;

import 'package:enjoy_player/features/shadow_reading/domain/echo_region_analysis.dart';
import 'package:enjoy_player/features/shadow_reading/domain/pitch_contour_runs.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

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

const double kPitchChartHorizontalInset = 8;
const double kPitchChartVerticalInset = 8;

class StaticPitchContourPainter extends CustomPainter {
  StaticPitchContourPainter({
    required this.points,
    required this.referenceColor,
    required this.userColor,
    required this.visibility,
    this.guideLineColor,
  }) : _guidePaint = guideLineColor == null
           ? null
           : (Paint()
               ..color = guideLineColor
               ..strokeWidth = 1),
       _waveformPaint = Paint()..color = referenceColor.withValues(alpha: 0.12),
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
  final Color? guideLineColor;
  final Paint? _guidePaint;
  final Paint _waveformPaint;
  final Paint _refPaint;
  final Paint _userPaint;

  Size? _cachedSize;
  Rect? _cachedChart;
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
    final chartWidth = math.max(
      0.0,
      size.width - kPitchChartHorizontalInset * 2,
    );
    final chartHeight = math.max(
      0.0,
      size.height - kPitchChartVerticalInset * 2,
    );
    final chart = Rect.fromLTWH(
      kPitchChartHorizontalInset,
      kPitchChartVerticalInset,
      chartWidth,
      chartHeight,
    );
    _cachedChart = chart;
    final maxT = points.last.t;
    if (maxT <= 0 || chartWidth <= 0 || chartHeight <= 0) {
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
    final guidePaint = _guidePaint;
    final chart = _cachedChart;
    if (guidePaint != null && chart != null && chart.width > 0) {
      final midY = chart.top + chart.height / 2;
      canvas.drawLine(
        Offset(chart.left, chart.top),
        Offset(chart.right, chart.top),
        guidePaint,
      );
      canvas.drawLine(
        Offset(chart.left, midY),
        Offset(chart.right, midY),
        guidePaint,
      );
      canvas.drawLine(
        Offset(chart.left, chart.bottom),
        Offset(chart.right, chart.bottom),
        guidePaint,
      );
    }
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
  bool shouldRepaint(covariant StaticPitchContourPainter oldDelegate) {
    return !listEquals(oldDelegate.points, points) ||
        oldDelegate.visibility != visibility ||
        oldDelegate.referenceColor != referenceColor ||
        oldDelegate.userColor != userColor ||
        oldDelegate.guideLineColor != guideLineColor;
  }
}

class PitchProgressPainter extends CustomPainter {
  PitchProgressPainter({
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
    const chartTop = kPitchChartVerticalInset;
    final chartBottom = size.height - kPitchChartVerticalInset;
    final chartWidth = size.width - kPitchChartHorizontalInset * 2;
    if (chartBottom <= chartTop || chartWidth <= 0) return;
    final px = kPitchChartHorizontalInset + prog * chartWidth;
    canvas.drawLine(Offset(px, chartTop), Offset(px, chartBottom), _paint);
  }

  @override
  bool shouldRepaint(covariant PitchProgressPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.progressListenable != progressListenable ||
        oldDelegate.progressColor != progressColor;
  }
}
