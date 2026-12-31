part of 'sentence_ruler.dart';

double _rulerTrackSpan(Size size) =>
    math.max(1.0, size.width - _kThumbInset * 2);

double _rulerTrackX(Size size, double fraction) =>
    _kThumbInset + _rulerTrackSpan(size) * fraction.clamp(0.0, 1.0);

class _RulerProgressPainter extends CustomPainter {
  _RulerProgressPainter({required this.tokens, required this.fraction})
    : _trackPaint = Paint()..color = tokens.sunk,
      _playedPaint = Paint()..color = tokens.original,
      super(repaint: fraction);

  final EnjoyThemeTokens tokens;
  final ValueListenable<double> fraction;
  final Paint _trackPaint;
  final Paint _playedPaint;

  @override
  void paint(Canvas canvas, Size size) {
    final t = tokens;
    final trackTop = size.height / 2 - t.strokeRulerTrack / 2;
    final span = _rulerTrackSpan(size);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(_kThumbInset, trackTop, span, t.strokeRulerTrack),
        const Radius.circular(2),
      ),
      _trackPaint,
    );

    final playedWidth = span * fraction.value.clamp(0.0, 1.0);
    if (playedWidth > 0) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            _kThumbInset,
            trackTop,
            playedWidth,
            t.strokeRulerTrack,
          ),
          const Radius.circular(2),
        ),
        _playedPaint,
      );
    }
  }

  @override
  bool shouldRepaint(_RulerProgressPainter old) => old.tokens != tokens;
}

class _RulerTickPainter extends CustomPainter {
  _RulerTickPainter({
    required this.tokens,
    required this.geometry,
    this.tickStrokeWidth = 1.0,
  }) : _tickPaint = Paint()
         ..color = tokens.tick
         ..strokeWidth = tickStrokeWidth,
       _loopFillPaint = Paint()..color = tokens.you.withValues(alpha: 0.18),
       _bracketPaint = Paint()
         ..color = tokens.you
         ..style = PaintingStyle.stroke
         ..strokeWidth = tokens.strokeLoopBracket
         ..strokeCap = StrokeCap.round,
       _dotPaint = Paint()..color = tokens.you;

  final EnjoyThemeTokens tokens;
  final RulerGeometry geometry;
  final double tickStrokeWidth;
  final Paint _tickPaint;
  final Paint _loopFillPaint;
  final Paint _bracketPaint;
  final Paint _dotPaint;
  final Path _bracketPath = Path();

  @override
  void paint(Canvas canvas, Size size) {
    final t = tokens;
    final trackTop = size.height / 2 - t.strokeRulerTrack / 2;

    var lastTickX = -double.infinity;
    for (final f in geometry.lineStartFractions) {
      final x = _rulerTrackX(size, f);
      if (x - lastTickX < 2.0) continue;
      lastTickX = x;
      canvas.drawLine(
        Offset(x, trackTop - 4),
        Offset(x, trackTop + t.strokeRulerTrack + 4),
        _tickPaint,
      );
    }

    if (geometry.loopStart != null && geometry.loopEnd != null) {
      final x0 = _rulerTrackX(size, geometry.loopStart!);
      final x1 = _rulerTrackX(size, geometry.loopEnd!);
      if (x1 > x0) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x0, trackTop, x1 - x0, t.strokeRulerTrack),
            const Radius.circular(2),
          ),
          _loopFillPaint,
        );
        const bracketHeight = 6.0;
        _bracketPath
          ..reset()
          ..moveTo(x0, trackTop - 3)
          ..lineTo(x0, trackTop - 3 - bracketHeight)
          ..lineTo(x1, trackTop - 3 - bracketHeight)
          ..lineTo(x1, trackTop - 3);
        canvas.drawPath(_bracketPath, _bracketPaint);
      }
    }

    final dotY = trackTop + t.strokeRulerTrack + 7;
    for (final index in geometry.practicedLineIndexes) {
      if (index < 0 || index >= geometry.lineStartFractions.length) continue;
      final x = _rulerTrackX(size, geometry.lineStartFractions[index]);
      canvas.drawCircle(Offset(x, dotY), 2.2, _dotPaint);
    }
  }

  @override
  bool shouldRepaint(_RulerTickPainter old) =>
      old.tokens != tokens ||
      old.geometry != geometry ||
      old.tickStrokeWidth != tickStrokeWidth;
}

class _RulerThumbPainter extends CustomPainter {
  _RulerThumbPainter({
    required this.tokens,
    required this.fraction,
    required this.hovered,
  }) : _fillPaint = Paint()..color = tokens.paper,
       _strokePaint = Paint()
         ..color = tokens.original
         ..style = PaintingStyle.stroke
         ..strokeWidth = 2,
       super(repaint: Listenable.merge([fraction, hovered]));

  final EnjoyThemeTokens tokens;
  final ValueListenable<double> fraction;
  final ValueListenable<bool> hovered;
  final Paint _fillPaint;
  final Paint _strokePaint;

  @override
  void paint(Canvas canvas, Size size) {
    final thumbX = _rulerTrackX(size, fraction.value);
    final thumbRadius = hovered.value ? 8.0 : 6.0;
    final thumbCenter = Offset(thumbX, size.height / 2);
    canvas.drawCircle(thumbCenter, thumbRadius, _fillPaint);
    canvas.drawCircle(thumbCenter, thumbRadius, _strokePaint);
  }

  @override
  bool shouldRepaint(_RulerThumbPainter old) => old.tokens != tokens;
}
