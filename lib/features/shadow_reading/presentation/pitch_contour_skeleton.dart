/// Loading placeholder for the pitch contour chart area.
library;

import 'dart:math' as math;

import 'package:enjoy_player/core/platform/mobile_platform.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/skeleton.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/pitch_contour_chart.dart';
import 'package:material_ui/material_ui.dart';

/// Placeholder footprint matching [PitchContourChart] height band.
class PitchContourChartSkeleton extends StatelessWidget {
  const PitchContourChartSkeleton({this.height, super.key});

  /// Canvas height matching [PitchContourChart.height].
  final double? height;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final resolvedHeight = height ?? (isMobilePlatform ? 72.0 : 88.0);
    return SkeletonTickerHost(
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: t.paper,
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(t.radiusTile),
            side: BorderSide(color: t.line),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 6, 4, 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                height: resolvedHeight,
                width: double.infinity,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Opacity(
                      opacity: 0.4,
                      child: Skeleton.box(
                        width: double.infinity,
                        height: resolvedHeight,
                        borderRadius: BorderRadius.circular(t.radiusSm),
                      ),
                    ),
                    CustomPaint(
                      painter: PitchContourSkeletonPainter(baseColor: t.shape),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Skeleton.line(width: 28, height: 10),
                    Skeleton.line(width: 28, height: 10),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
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
    const insetX = 8.0;
    final usableW = math.max(1.0, size.width - insetX * 2);
    const n = 44;
    final barW = usableW / n;
    final rnd = math.Random(42);
    final bars = <RRect>[];
    for (var i = 0; i < n; i++) {
      final h = math.min(
        size.height * 0.36,
        barW * (0.45 + rnd.nextDouble() * 1.1),
      );
      final x = insetX + i * barW + barW * 0.12;
      final top = size.height - 6 - h;
      bars.add(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, top, math.max(1.0, barW * 0.76), h),
          const Radius.circular(2),
        ),
      );
    }
    final path = Path();
    const steps = 48;
    for (var i = 0; i <= steps; i++) {
      final t = i / steps;
      final x = insetX + t * usableW;
      final y =
          size.height * 0.34 + math.sin(t * math.pi * 5) * size.height * 0.12;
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
