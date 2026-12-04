library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

class LoadingIcon extends StatefulWidget {
  const LoadingIcon({
    super.key,
    this.size = 18,
    this.strokeWidth = 2,
    this.color,
    this.value,
  });

  final double size;
  final double strokeWidth;
  final Color? color;

  /// When non-null, draws a determinate spinner (`0…1`).
  final double? value;

  @override
  State<LoadingIcon> createState() => _LoadingIconState();
}

class _LoadingIconState extends State<LoadingIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  Paint? _trackPaint;
  Paint? _arcPaint;
  Color? _paintColor;
  double? _paintStrokeWidth;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant LoadingIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      _syncAnimation();
    }
  }

  void _syncAnimation() {
    final instant = MediaQuery.disableAnimationsOf(context);
    if (widget.value != null || instant) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _syncPaints(Color color, double strokeWidth) {
    if (_paintColor == color && _paintStrokeWidth == strokeWidth) return;
    _paintColor = color;
    _paintStrokeWidth = strokeWidth;
    _trackPaint = Paint()
      ..color = color.withValues(alpha: 0.14)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    _arcPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? Theme.of(context).colorScheme.primary;
    _syncPaints(color, widget.strokeWidth);
    return Semantics(
      label: MaterialLocalizations.of(context).refreshIndicatorSemanticLabel,
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            return CustomPaint(
              painter: _ArcSpinnerPainter(
                progress: _controller.value,
                value: widget.value,
                trackPaint: _trackPaint!,
                arcPaint: _arcPaint!,
                strokeWidth: widget.strokeWidth,
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ArcSpinnerPainter extends CustomPainter {
  const _ArcSpinnerPainter({
    required this.progress,
    required this.value,
    required this.trackPaint,
    required this.arcPaint,
    required this.strokeWidth,
  });

  final double progress;
  final double? value;
  final Paint trackPaint;
  final Paint arcPaint;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    if (radius <= 0) return;
    final center = Offset(size.width / 2, size.height / 2);
    final rect = Rect.fromCircle(center: center, radius: radius);

    canvas.drawCircle(center, radius, trackPaint);

    if (value != null) {
      final sweep = 2 * math.pi * value!.clamp(0.0, 1.0);
      canvas.drawArc(rect, -math.pi / 2, sweep, false, arcPaint);
      return;
    }

    final start = -math.pi / 2 + 2 * math.pi * progress;
    canvas.drawArc(rect, start, 2 * math.pi * 0.72, false, arcPaint);
  }

  @override
  bool shouldRepaint(covariant _ArcSpinnerPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.value != value ||
        oldDelegate.trackPaint != trackPaint ||
        oldDelegate.arcPaint != arcPaint ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}
