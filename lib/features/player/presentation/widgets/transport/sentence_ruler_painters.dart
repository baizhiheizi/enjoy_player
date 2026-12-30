part of 'sentence_ruler.dart';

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
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, trackTop, size.width, t.strokeRulerTrack),
        const Radius.circular(2),
      ),
      _trackPaint,
    );

    final playedWidth = size.width * fraction.value.clamp(0.0, 1.0);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, trackTop, playedWidth, t.strokeRulerTrack),
        const Radius.circular(2),
      ),
      _playedPaint,
    );
  }

  @override
  bool shouldRepaint(_RulerProgressPainter old) => old.tokens != tokens;
}

class _RulerTickPainter extends CustomPainter {
  _RulerTickPainter({required this.tokens, required this.geometry})
    : _tickPaint = Paint()
        ..color = tokens.tick
        ..strokeWidth = 1,
      _loopFillPaint = Paint()..color = tokens.you.withValues(alpha: 0.18),
      _bracketPaint = Paint()
        ..color = tokens.you
        ..style = PaintingStyle.stroke
        ..strokeWidth = tokens.strokeLoopBracket
        ..strokeCap = StrokeCap.round,
      _dotPaint = Paint()..color = tokens.you;

  final EnjoyThemeTokens tokens;
  final RulerGeometry geometry;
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
      final x = size.width * f;
      if (x - lastTickX < 2.0) continue;
      lastTickX = x;
      canvas.drawLine(
        Offset(x, trackTop - 4),
        Offset(x, trackTop + t.strokeRulerTrack + 4),
        _tickPaint,
      );
    }

    if (geometry.loopStart != null && geometry.loopEnd != null) {
      final x0 = size.width * geometry.loopStart!.clamp(0.0, 1.0);
      final x1 = size.width * geometry.loopEnd!.clamp(0.0, 1.0);
      if (x1 > x0) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x0, trackTop, x1 - x0, t.strokeRulerTrack),
            const Radius.circular(2),
          ),
          _loopFillPaint,
        );
        const bracketHeight = 7;
        _bracketPath
          ..reset()
          ..moveTo(x0, trackTop - 2)
          ..lineTo(x0, trackTop - 2 - bracketHeight)
          ..lineTo(x1, trackTop - 2 - bracketHeight)
          ..lineTo(x1, trackTop - 2);
        canvas.drawPath(_bracketPath, _bracketPaint);
      }
    }

    for (final index in geometry.practicedLineIndexes) {
      if (index < 0 || index >= geometry.lineStartFractions.length) continue;
      final x = size.width * geometry.lineStartFractions[index];
      canvas.drawCircle(Offset(x, trackTop - 8), 2.5, _dotPaint);
    }
  }

  @override
  bool shouldRepaint(_RulerTickPainter old) =>
      old.tokens != tokens || old.geometry != geometry;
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
    final playedWidth = size.width * fraction.value.clamp(0.0, 1.0);
    final thumbRadius = hovered.value ? 8.0 : 6.0;
    final thumbCenter = Offset(playedWidth, size.height / 2);
    canvas.drawCircle(thumbCenter, thumbRadius, _fillPaint);
    canvas.drawCircle(thumbCenter, thumbRadius, _strokePaint);
  }

  @override
  bool shouldRepaint(_RulerThumbPainter old) => old.tokens != tokens;
}
