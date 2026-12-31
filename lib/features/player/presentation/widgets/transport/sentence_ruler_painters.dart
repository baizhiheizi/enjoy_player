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
    final trackHeight = tokens.strokeRulerTrack;
    final radius = Radius.circular(trackHeight / 2);
    final trackTop = size.height / 2 - trackHeight / 2;
    final span = _rulerTrackSpan(size);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(_kThumbInset, trackTop, span, trackHeight),
        radius,
      ),
      _trackPaint,
    );

    final playedWidth = span * fraction.value.clamp(0.0, 1.0);
    if (playedWidth > 0) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(_kThumbInset, trackTop, playedWidth, trackHeight),
          radius,
        ),
        _playedPaint,
      );
    }
  }

  @override
  bool shouldRepaint(_RulerProgressPainter old) => old.tokens != tokens;
}

class _RulerTickPainter extends CustomPainter {
  _RulerTickPainter({required this.tokens, required this.geometry})
    : _highlightPaint = Paint()
        ..color = tokens.original.withValues(alpha: 0.30),
      _loopPaint = Paint()..color = tokens.you,
      _dotPaint = Paint()..color = tokens.you;

  final EnjoyThemeTokens tokens;
  final RulerGeometry geometry;
  final Paint _highlightPaint;
  final Paint _loopPaint;
  final Paint _dotPaint;

  @override
  void paint(Canvas canvas, Size size) {
    final trackHeight = tokens.strokeRulerTrack;
    final radius = Radius.circular(trackHeight / 2);
    final trackTop = size.height / 2 - trackHeight / 2;

    for (final span in geometry.highlightSpans) {
      final x0 = _rulerTrackX(size, span.start);
      final x1 = _rulerTrackX(size, span.end);
      final width = math.max(3.0, x1 - x0);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x0, trackTop, width, trackHeight),
          radius,
        ),
        _highlightPaint,
      );
    }

    if (geometry.loopStart != null && geometry.loopEnd != null) {
      final x0 = _rulerTrackX(size, geometry.loopStart!);
      final x1 = _rulerTrackX(size, geometry.loopEnd!);
      if (x1 > x0) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x0, trackTop, x1 - x0, trackHeight),
            radius,
          ),
          _loopPaint,
        );
      }
    }

    final dotY = trackTop + trackHeight + 5.0;
    for (final index in geometry.practicedLineIndexes) {
      if (index < 0 || index >= geometry.lineStartFractions.length) continue;
      final x = _rulerTrackX(size, geometry.lineStartFractions[index]);
      canvas.drawCircle(Offset(x, dotY), 1.5, _dotPaint);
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
    required this.inEcho,
  }) : _fillPaint = Paint()..color = inEcho ? tokens.you : tokens.original,
       super(repaint: Listenable.merge([fraction, hovered]));

  final EnjoyThemeTokens tokens;
  final ValueListenable<double> fraction;
  final ValueListenable<bool> hovered;
  final bool inEcho;
  final Paint _fillPaint;

  @override
  void paint(Canvas canvas, Size size) {
    final thumbX = _rulerTrackX(size, fraction.value);
    final thumbRadius = hovered.value ? 6.5 : 5.0;
    canvas.drawCircle(Offset(thumbX, size.height / 2), thumbRadius, _fillPaint);
  }

  @override
  bool shouldRepaint(_RulerThumbPainter old) =>
      old.tokens != tokens || old.inEcho != inEcho;
}
