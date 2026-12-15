/// Hidden-text renderer for hide-text practice (Duet, ADR-0093).
///
/// When practice hides a line, the cue body renders as rounded `shape`
/// bars sized from the hidden words' text boxes instead of a Gaussian
/// blur (ADR-0093 decision 3 — cheaper to paint, same reveal rules).
/// When revealed, the real child renders unchanged. Semantics, lookup,
/// and selection on revealed lines are untouched.
library;

import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/cache/lru_store.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/utils/text_normalization.dart';

/// Measured word-bar widths keyed by (text, fontSize, weight); entries are
/// computed once per line layout and reused across hover rebuilds.
@visibleForTesting
final L1Store<String, List<double>> shapeWidthCache =
    L1Store<String, List<double>>(capacity: 512);

@visibleForTesting
List<double> shapeWidthsFor(String text, double fontSize, FontWeight weight) {
  final key = '$text|$fontSize|$weight';
  final cached = shapeWidthCache.peek(key);
  if (cached != null) return cached;
  final style = TextStyle(fontSize: fontSize, fontWeight: weight);
  final tp = TextPainter(textDirection: TextDirection.ltr);
  final widths = <double>[];
  try {
    for (final word in text.split(whitespaceRunRegExp)) {
      if (word.isEmpty) continue;
      tp.text = TextSpan(text: word, style: style);
      tp.layout();
      widths.add(tp.width.clamp(fontSize * 0.5, fontSize * 6.0));
    }
  } finally {
    tp.dispose();
  }
  shapeWidthCache.put(key, widths);
  return widths;
}

@visibleForTesting
class TranscriptBlurText extends StatelessWidget {
  const TranscriptBlurText({
    super.key,
    required this.revealed,
    required this.child,
    this.shapeWords,
    this.shapeFontSize,
    this.shapeColor,
    this.onShapesTap,
    this.onShapesLongPress,
  });

  /// When `true` the child is rendered unchanged.
  final bool revealed;

  /// The text widget(s) to wrap. Layout-affecting wrappers MUST NOT be
  /// inserted above this point — see [data-model.md] § 2.
  final Widget child;

  /// The hidden line's words. When null (or when revealed) the shapes are
  /// skipped and the child renders (blurring is gone in Duet — the only
  /// hidden presentation is the shapes).
  final String? shapeWords;

  /// Font size the bars emulate.
  final double? shapeFontSize;

  final Color? shapeColor;

  /// Tap on the hidden shapes — same reveal rules as the blurred text it
  /// replaces (hold-to-peek on selectable cues).
  final VoidCallback? onShapesTap;

  /// Long-press on the hidden shapes — starts the same reveal hold as
  /// [onShapesTap] without any seek (the touch peek gesture).
  final VoidCallback? onShapesLongPress;

  @override
  Widget build(BuildContext context) {
    if (revealed) return child;
    final words = shapeWords;
    final fontSize = shapeFontSize;
    if (words == null || words.trim().isEmpty || fontSize == null) {
      return child;
    }
    final t = EnjoyThemeTokens.of(context);
    final widths = shapeWidthsFor(words, fontSize, FontWeight.w400);
    final color = shapeColor ?? t.shape;
    final spacing = fontSize * 0.3;
    const runSpacing = 10.0;
    final barHeight = fontSize * 0.62;
    final radius = Radius.circular(fontSize * 0.2);
    final textDirection = Directionality.maybeOf(context) ?? TextDirection.ltr;
    final bars = LayoutBuilder(
      builder: (context, constraints) {
        final layout = _layoutBlurBars(
          widths: widths,
          constraints: constraints,
          spacing: spacing,
          runSpacing: runSpacing,
          barHeight: barHeight,
          textDirection: textDirection,
        );
        return CustomPaint(
          size: layout.size,
          painter: _BlurBarsPainter(
            rects: layout.rects,
            radius: radius,
            color: color,
          ),
        );
      },
    );
    if (onShapesTap == null && onShapesLongPress == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: bars,
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onShapesTap,
        onLongPress: onShapesLongPress,
        child: bars,
      ),
    );
  }
}

({Size size, List<Rect> rects}) _layoutBlurBars({
  required List<double> widths,
  required BoxConstraints constraints,
  required double spacing,
  required double runSpacing,
  required double barHeight,
  required TextDirection textDirection,
}) {
  if (widths.isEmpty) {
    return (size: constraints.constrain(Size.zero), rects: const []);
  }
  final maxWidth = constraints.maxWidth;
  final rects = <Rect>[];
  var x = 0.0;
  var y = 0.0;
  var maxRunWidth = 0.0;
  var runCount = 0;

  for (final rawWidth in widths) {
    final childWidth = maxWidth.isFinite
        ? math.min(rawWidth, maxWidth)
        : rawWidth;
    if (runCount > 0 && x + spacing + childWidth > maxWidth) {
      maxRunWidth = math.max(maxRunWidth, x);
      y += barHeight + runSpacing;
      x = 0.0;
      runCount = 0;
    }
    if (runCount > 0) {
      x += spacing;
    }
    rects.add(Rect.fromLTWH(x, y, childWidth, barHeight));
    x += childWidth;
    runCount++;
  }
  maxRunWidth = math.max(maxRunWidth, x);
  final size = constraints.constrain(Size(maxRunWidth, y + barHeight));

  if (textDirection == TextDirection.rtl) {
    for (var i = 0; i < rects.length; i++) {
      final r = rects[i];
      rects[i] = Rect.fromLTWH(size.width - r.right, r.top, r.width, r.height);
    }
  }
  return (size: size, rects: rects);
}

class _BlurBarsPainter extends CustomPainter {
  _BlurBarsPainter({
    required this.rects,
    required this.radius,
    required this.color,
  }) : _paint = Paint()
         ..color = color
         ..style = PaintingStyle.fill;

  final List<Rect> rects;
  final Radius radius;
  final Color color;
  final Paint _paint;

  @override
  void paint(Canvas canvas, Size size) {
    if (rects.isEmpty) return;
    for (final rect in rects) {
      canvas.drawRRect(RRect.fromRectAndRadius(rect, radius), _paint);
    }
  }

  @override
  bool shouldRepaint(covariant _BlurBarsPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.radius != radius ||
      !listEquals(oldDelegate.rects, rects);
}
