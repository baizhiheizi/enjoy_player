/// Paints the active karaoke word underline over a static [Text.rich] child
/// via [activeWordListenable] so word ticks repaint without rebuilding or
/// re-laying out the paragraph.
library;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/data/subtitle/current_transcript_word.dart';
import 'package:enjoy_player/data/subtitle/transcript_line.dart';

class TranscriptKaraokeUnderline extends SingleChildRenderObjectWidget {
  const TranscriptKaraokeUnderline({
    required this.plainText,
    required this.timeline,
    required this.activeWordListenable,
    required this.underlineColor,
    required super.child,
    super.key,
  });

  final String plainText;
  final List<TranscriptWord>? timeline;
  final ValueListenable<int?> activeWordListenable;
  final Color underlineColor;

  @override
  RenderTranscriptKaraokeUnderline createRenderObject(BuildContext context) {
    return RenderTranscriptKaraokeUnderline(
      plainText: plainText,
      timeline: timeline,
      activeWordListenable: activeWordListenable,
      underlineColor: underlineColor,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    RenderTranscriptKaraokeUnderline renderObject,
  ) {
    renderObject
      ..plainText = plainText
      ..timeline = timeline
      ..activeWordListenable = activeWordListenable
      ..underlineColor = underlineColor;
  }
}

class RenderTranscriptKaraokeUnderline extends RenderProxyBox {
  RenderTranscriptKaraokeUnderline({
    required this._plainText,
    required this._timeline,
    required this._activeWordListenable,
    required Color underlineColor,
  }) : _underlineColor = underlineColor,
       _paint = Paint()
         ..color = underlineColor
         ..strokeWidth = 2
         ..style = PaintingStyle.stroke;

  String _plainText;
  List<TranscriptWord>? _timeline;
  ValueListenable<int?> _activeWordListenable;
  Color _underlineColor;
  final Paint _paint;

  set plainText(String value) {
    if (_plainText == value) return;
    _plainText = value;
    markNeedsPaint();
  }

  set timeline(List<TranscriptWord>? value) {
    if (identical(_timeline, value)) return;
    _timeline = value;
    markNeedsPaint();
  }

  set activeWordListenable(ValueListenable<int?> value) {
    if (identical(_activeWordListenable, value)) return;
    if (attached) {
      _activeWordListenable.removeListener(markNeedsPaint);
    }
    _activeWordListenable = value;
    if (attached) {
      _activeWordListenable.addListener(markNeedsPaint);
    }
    markNeedsPaint();
  }

  set underlineColor(Color value) {
    if (_underlineColor == value) return;
    _underlineColor = value;
    _paint.color = value;
    markNeedsPaint();
  }

  WordTextRange? get _currentRange {
    final wordIndex = _activeWordListenable.value;
    if (wordIndex == null) return null;
    final range = wordHighlightRange(_plainText, _timeline, wordIndex);
    if (range == null || !range.isValid) return null;
    return range;
  }

  @visibleForTesting
  String? get debugHighlightedText {
    final range = _currentRange;
    if (range == null) return null;
    final end = range.end.clamp(0, _plainText.length);
    final start = range.start.clamp(0, end);
    if (end <= start) return null;
    return _plainText.substring(start, end);
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _activeWordListenable.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _activeWordListenable.removeListener(markNeedsPaint);
    super.detach();
  }

  RenderParagraph? _findParagraph(RenderObject? root) {
    if (root == null) return null;
    if (root is RenderParagraph) return root;
    RenderParagraph? found;
    root.visitChildren((child) {
      found ??= _findParagraph(child);
    });
    return found;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    super.paint(context, offset);
    final range = _currentRange;
    if (range == null) return;
    final paragraph = _findParagraph(child);
    if (paragraph == null) return;
    final boxes = paragraph.getBoxesForSelection(
      TextSelection(baseOffset: range.start, extentOffset: range.end),
    );
    if (boxes.isEmpty) return;
    final transform = paragraph.getTransformTo(this);
    final canvas = context.canvas;
    for (final box in boxes) {
      final local = MatrixUtils.transformRect(transform, box.toRect());
      final y = offset.dy + local.bottom - 1;
      canvas.drawLine(
        Offset(offset.dx + local.left, y),
        Offset(offset.dx + local.right, y),
        _paint,
      );
    }
  }
}
