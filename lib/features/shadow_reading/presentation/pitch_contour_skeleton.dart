/// Loading placeholder for the pitch contour chart area.
library;

import 'dart:math' as math;

import 'package:enjoy_player/features/shadow_reading/presentation/pitch_contour_chart.dart';
import 'package:material_ui/material_ui.dart';

/// Placeholder footprint matching [PitchContourChart] height band.
class PitchContourChartSkeleton extends StatelessWidget {
  const PitchContourChartSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context).colorScheme.surfaceContainerHighest
        .withValues(alpha: 0.6);
    return SizedBox(
      height: 160,
      width: double.infinity,
      child: CustomPaint(painter: PitchContourSkeletonPainter(baseColor: base)),
    );
  }
}

/// Deterministic bars and sine stroke drawn by [PitchContourChartSkeleton].
class PitchContourSkeletonPainter extends CustomPainter {
  PitchContourSkeletonPainter({required this.baseColor})
    : _barPaint = Paint()..color = baseColor,
      _linePaint = Paint()
        ..color = baseColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round;

  final Color baseColor;
  final Paint _barPaint;
  final Paint _linePaint;

  Size? _cachedSize;
  List<RRect>? _cachedBars;
  Path? _cachedWave;

  void _ensureGeometry(Size size) {
    if (_cachedSize == size && _cachedBars != null && _cachedWave != null) {
      return;
    }
    const n = 44;
    final barW = size.width / n;
    final rnd = math.Random(42);
    final bars = <RRect>[];
    for (var i = 0; i < n; i++) {
      final h = barW * (0.45 + rnd.nextDouble() * 1.1);
      final x = i * barW + barW * 0.12;
      final top = size.height * 0.52 + (size.height * 0.42 - h);
      bars.add(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, top, barW * 0.76, h),
          const Radius.circular(2),
        ),
      );
    }
    final path = Path();
    const steps = 48;
    for (var i = 0; i <= steps; i++) {
      final t = i / steps;
      final x = t * size.width;
      final y =
          size.height * 0.26 + math.sin(t * math.pi * 5) * size.height * 0.09;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    _cachedSize = size;
    _cachedBars = bars;
    _cachedWave = path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    _ensureGeometry(size);
    for (final bar in _cachedBars!) {
      canvas.drawRRect(bar, _barPaint);
    }
    canvas.drawPath(_cachedWave!, _linePaint);
  }

  @override
  bool shouldRepaint(covariant PitchContourSkeletonPainter oldDelegate) =>
      oldDelegate.baseColor != baseColor;
}
