/// Hidden-text renderer for hide-text practice (Duet, ADR-0093).
///
/// Renders rounded shape bars sized from estimated word advance widths so
/// long transcripts avoid synchronous [TextPainter.layout] calls in build.
library;

import 'dart:math' as math;

import 'package:enjoy_player/core/cache/lru_store.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/utils/text_normalization.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

/// Estimated word-bar widths keyed by (text, fontSize, weight).
@visibleForTesting
final L1Store<String, List<double>> shapeWidthCache =
    L1Store<String, List<double>>(capacity: 4096);

double _weightScale(FontWeight weight) {
  final value = weight.value;
  if (value >= 600) return 1.05;
  if (value >= 500) return 1.02;
  return 1.0;
}

double _runeAdvanceEm(int rune) {
  if (rune > 0xFFFF) return 1.05;
  if (rune < 0x80) {
    if (rune >= 0x41 && rune <= 0x5A) {
      if (rune == 0x49 || rune == 0x4A) return 0.34;
      if (rune == 0x4D || rune == 0x57) return 0.86;
      return 0.64;
    }
    if (rune >= 0x61 && rune <= 0x7A) {
      if (rune == 0x69 || rune == 0x6C || rune == 0x6A) return 0.28;
      if (rune == 0x66 || rune == 0x72 || rune == 0x74) return 0.35;
      if (rune == 0x6D || rune == 0x77) return 0.82;
      return 0.52;
    }
    if (rune >= 0x30 && rune <= 0x39) return 0.55;
    if (rune == 0x40 || rune == 0x25 || rune == 0x26) return 0.84;
    if (rune == 0x2E ||
        rune == 0x2C ||
        rune == 0x3A ||
        rune == 0x3B ||
        rune == 0x27 ||
        rune == 0x21 ||
        rune == 0x7C ||
        rune == 0x28 ||
        rune == 0x29 ||
        rune == 0x5B ||
        rune == 0x5D ||
        rune == 0x2D) {
      return 0.30;
    }
    return 0.50;
  }
  if ((rune >= 0x0300 && rune <= 0x036F) ||
      (rune >= 0x0591 && rune <= 0x05C7) ||
      (rune >= 0x064B && rune <= 0x065F) ||
      (rune >= 0x0670 && rune <= 0x0670) ||
      (rune >= 0x200B && rune <= 0x200F) ||
      (rune >= 0xFE00 && rune <= 0xFE0F)) {
    return 0.0;
  }
  if ((rune >= 0x1100 && rune <= 0x115F) ||
      (rune >= 0x2E80 && rune <= 0xA4CF) ||
      (rune >= 0xAC00 && rune <= 0xD7A3) ||
      (rune >= 0xF900 && rune <= 0xFAFF) ||
      (rune >= 0xFE10 && rune <= 0xFE6F) ||
      (rune >= 0xFF00 && rune <= 0xFF60) ||
      (rune >= 0xFFE0 && rune <= 0xFFE6)) {
    return 0.98;
  }
  if (rune >= 0x0600 && rune <= 0x06FF) return 0.46;
  return 0.54;
}

double _estimateWordWidth(String word, double fontSize, double weightFactor) {
  var em = 0.0;
  for (final rune in word.runes) {
    em += _runeAdvanceEm(rune);
  }
  return (em * fontSize * weightFactor).clamp(fontSize * 0.5, fontSize * 6.0);
}

/// Returns clamped placeholder bar widths for each whitespace-delimited word.
@visibleForTesting
List<double> shapeWidthsFor(String text, double fontSize, FontWeight weight) {
  final key = '$text|$fontSize|$weight';
  final cached = shapeWidthCache.peek(key);
  if (cached != null) return cached;
  final weightFactor = _weightScale(weight);
  final widths = <double>[];
  for (final word in text.split(whitespaceRunRegExp)) {
    if (word.isEmpty) continue;
    widths.add(_estimateWordWidth(word, fontSize, weightFactor));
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
    this.maxLines,
    this.onShapesTap,
    this.onShapesLongPress,
  });

  /// When `true` the child is rendered unchanged.
  final bool revealed;

  /// The text widget(s) to wrap. Layout-affecting wrappers must not be
  /// inserted above this point.
  final Widget child;

  /// The hidden line's words. When null or blank the child renders unchanged.
  final String? shapeWords;

  /// Font size the bars emulate.
  final double? shapeFontSize;

  final Color? shapeColor;

  /// Optional maximum line count for hidden word-shape bars.
  final int? maxLines;

  /// Tap on the hidden shapes to start the peek hold.
  final VoidCallback? onShapesTap;

  /// Long-press on the hidden shapes to start the peek hold.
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
          maxLines: maxLines,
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
  int? maxLines,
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
  var lineIndex = 0;

  for (final rawWidth in widths) {
    final childWidth = maxWidth.isFinite
        ? math.min(rawWidth, maxWidth)
        : rawWidth;
    if (runCount > 0 && x + spacing + childWidth > maxWidth) {
      maxRunWidth = math.max(maxRunWidth, x);
      if (maxLines != null && lineIndex + 1 >= maxLines) {
        break;
      }
      lineIndex++;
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
