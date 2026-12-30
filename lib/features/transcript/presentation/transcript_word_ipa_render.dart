/// Render objects backing [TranscriptAlignedWords].
library;

import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable, setEquals;
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/data/subtitle/transcript_line.dart';
import 'package:enjoy_player/data/subtitle/transcript_word_ipa.dart';

part 'transcript_word_ipa_selectable_render.dart';

const double _kIpaTopGap = 2.0;
const double _kIpaStartInset = 1.0;

@visibleForTesting
typedef AlignedWordDebugEntry = ({
  int wordIndex,
  String text,
  String? ipa,
  Color? ipaColor,
  Rect wordRect,
  Rect? ipaRect,
});

/// Shared layout and painting parameters for aligned-word render objects.
final class AlignedWordsLayoutConfig {
  const AlignedWordsLayoutConfig({
    required this.words,
    required this.ipaStyle,
    required this.activeWordIndex,
    required this.activeWordIndexListenable,
    required this.activeUnderlineColor,
    required this.spacing,
    required this.runSpacing,
    required this.textDirection,
    required this.textScaler,
    required this.onIpaTap,
  });

  final List<TranscriptWord> words;
  final TextStyle ipaStyle;
  final int? activeWordIndex;
  final ValueListenable<int?>? activeWordIndexListenable;
  final Color activeUnderlineColor;
  final double spacing;
  final double runSpacing;
  final TextDirection textDirection;
  final TextScaler textScaler;
  final ValueChanged<int>? onIpaTap;
}

class _SlotLayout {
  _SlotLayout({
    required this.wordIndex,
    required this.wordSize,
    required this.ipaPainter,
    required this.slotWidth,
    required this.slotHeight,
  });

  final int wordIndex;
  final Size wordSize;
  final TextPainter? ipaPainter;
  final double slotWidth;
  final double slotHeight;
  Offset wordOffset = Offset.zero;
  Offset ipaOffset = Offset.zero;
}

Rect? _ipaRectFor(_SlotLayout slot) {
  final ipa = slot.ipaPainter;
  return ipa == null ? null : (slot.ipaOffset & ipa.size);
}

mixin _AlignedWordsLayoutMixin on RenderBox {
  late AlignedWordsLayoutConfig _config;
  final List<TextPainter?> _ipaPainters = [];
  List<_SlotLayout> _slots = const [];
  final Paint _underlinePaint = Paint()
    ..strokeWidth = 2
    ..style = PaintingStyle.stroke;
  TapGestureRecognizer? _tapRecognizer;

  int? get _effectiveActiveWord =>
      _config.activeWordIndexListenable?.value ?? _config.activeWordIndex;

  void _syncTapRecognizer() {
    if (_config.onIpaTap != null) {
      _tapRecognizer ??= TapGestureRecognizer()
        ..onTapUp = (details) {
          final idx = _ipaIndexAt(details.localPosition);
          final cb = _config.onIpaTap;
          if (idx != null && cb != null) cb(idx);
        };
    } else {
      _tapRecognizer?.dispose();
      _tapRecognizer = null;
    }
  }

  void _disposeIpaPainters() {
    for (final p in _ipaPainters) {
      p?.dispose();
    }
    _ipaPainters.clear();
  }

  void _rebuildIpaPainters() {
    _disposeIpaPainters();
    for (final word in _config.words) {
      final ipa = wordIpaSpelling(word);
      if (ipa == null || ipa.isEmpty) {
        _ipaPainters.add(null);
      } else {
        _ipaPainters.add(
          TextPainter(
            text: TextSpan(text: ipa, style: _config.ipaStyle),
            textDirection: _config.textDirection,
            textScaler: _config.textScaler,
            maxLines: 1,
          )..layout(),
        );
      }
    }
  }

  Size _arrangeSlots(List<_SlotLayout> slots, double maxWidth) {
    if (slots.isEmpty) return Size.zero;
    final runs = <List<_SlotLayout>>[];
    final runWidths = <double>[];
    var current = <_SlotLayout>[];
    var runWidth = 0.0;
    final spacing = _config.spacing;

    for (final slot in slots) {
      final addWidth = current.isEmpty
          ? slot.slotWidth
          : spacing + slot.slotWidth;
      if (current.isNotEmpty &&
          maxWidth.isFinite &&
          runWidth + addWidth > maxWidth) {
        runs.add(current);
        runWidths.add(runWidth);
        current = [slot];
        runWidth = slot.slotWidth;
      } else {
        current.add(slot);
        runWidth += addWidth;
      }
    }
    if (current.isNotEmpty) {
      runs.add(current);
      runWidths.add(runWidth);
    }

    var maxRunWidth = 0.0;
    for (final w in runWidths) {
      if (w > maxRunWidth) maxRunWidth = w;
    }
    final containerWidth = maxWidth.isFinite
        ? math.min(maxRunWidth, maxWidth)
        : maxRunWidth;

    var y = 0.0;
    for (var r = 0; r < runs.length; r++) {
      final run = runs[r];
      var runHeight = 0.0;
      for (final slot in run) {
        if (slot.slotHeight > runHeight) runHeight = slot.slotHeight;
      }
      if (_config.textDirection == TextDirection.rtl) {
        var x = containerWidth;
        for (final slot in run) {
          x -= slot.slotWidth;
          final ipa = slot.ipaPainter;
          slot
            ..wordOffset = Offset(x + slot.slotWidth - slot.wordSize.width, y)
            ..ipaOffset = Offset(
              ipa == null
                  ? 0.0
                  : x + slot.slotWidth - ipa.width - _kIpaStartInset,
              y + slot.wordSize.height + _kIpaTopGap,
            );
          x -= spacing;
        }
      } else {
        var x = 0.0;
        for (final slot in run) {
          slot
            ..wordOffset = Offset(x, y)
            ..ipaOffset = Offset(
              x + _kIpaStartInset,
              y + slot.wordSize.height + _kIpaTopGap,
            );
          x += slot.slotWidth + spacing;
        }
      }
      y += runHeight + (r + 1 < runs.length ? _config.runSpacing : 0.0);
    }
    return Size(containerWidth, y);
  }

  _SlotLayout _slotFor(int index, Size wordSize) {
    final ipa = _ipaPainters[index];
    return _SlotLayout(
      wordIndex: index,
      wordSize: wordSize,
      ipaPainter: ipa,
      slotWidth: ipa == null
          ? wordSize.width
          : math.max(wordSize.width, ipa.width + _kIpaStartInset),
      slotHeight: ipa == null
          ? wordSize.height
          : wordSize.height + _kIpaTopGap + ipa.height,
    );
  }

  int? _ipaIndexAt(Offset position) {
    if (_config.onIpaTap == null) return null;
    for (final slot in _slots) {
      final rect = _ipaRectFor(slot);
      if (rect != null && rect.contains(position)) return slot.wordIndex;
    }
    return null;
  }

  void _paintIpaAndUnderline(Canvas canvas, Offset offset) {
    final activeIdx = _effectiveActiveWord;
    _underlinePaint.color = _config.activeUnderlineColor;
    for (final slot in _slots) {
      slot.ipaPainter?.paint(canvas, offset + slot.ipaOffset);
      if (activeIdx == slot.wordIndex) {
        final y = offset.dy + slot.wordOffset.dy + slot.wordSize.height - 1;
        canvas.drawLine(
          Offset(offset.dx + slot.wordOffset.dx, y),
          Offset(offset.dx + slot.wordOffset.dx + slot.wordSize.width, y),
          _underlinePaint,
        );
      }
    }
  }

  @visibleForTesting
  int? get debugActiveWordIndex => _effectiveActiveWord;

  @visibleForTesting
  List<AlignedWordDebugEntry> get debugEntries => [
    for (final slot in _slots)
      (
        wordIndex: slot.wordIndex,
        text: _config.words[slot.wordIndex].text,
        ipa: wordIpaSpelling(_config.words[slot.wordIndex]),
        ipaColor: _config.ipaStyle.color,
        wordRect: slot.wordOffset & slot.wordSize,
        ipaRect: _ipaRectFor(slot),
      ),
  ];

  @override
  bool hitTestSelf(Offset position) => _ipaIndexAt(position) != null;

  @override
  void handleEvent(PointerEvent event, BoxHitTestEntry entry) {
    if (event is PointerDownEvent &&
        _config.onIpaTap != null &&
        _ipaIndexAt(entry.localPosition) != null) {
      _tapRecognizer?.addPointer(event);
    }
  }

  void _attachActiveListenable() =>
      _config.activeWordIndexListenable?.addListener(markNeedsPaint);

  void _detachActiveListenable() =>
      _config.activeWordIndexListenable?.removeListener(markNeedsPaint);

  void _disposeMixin() {
    _disposeIpaPainters();
    _tapRecognizer?.dispose();
    _tapRecognizer = null;
  }

  void _applyConfig(AlignedWordsLayoutConfig next) {
    final prev = _config;
    final wordsChanged = !identical(prev.words, next.words);
    final ipaChanged =
        wordsChanged ||
        prev.ipaStyle != next.ipaStyle ||
        prev.textDirection != next.textDirection ||
        prev.textScaler != next.textScaler;
    final layoutChanged =
        ipaChanged ||
        prev.spacing != next.spacing ||
        prev.runSpacing != next.runSpacing;
    final listenableChanged = !identical(
      prev.activeWordIndexListenable,
      next.activeWordIndexListenable,
    );
    if (listenableChanged && attached) _detachActiveListenable();
    _config = next;
    _syncTapRecognizer();
    if (listenableChanged && attached) _attachActiveListenable();
    if (listenableChanged ||
        prev.activeWordIndex != next.activeWordIndex ||
        prev.activeUnderlineColor != next.activeUnderlineColor) {
      markNeedsPaint();
    }
    if (ipaChanged) _rebuildIpaPainters();
    if (layoutChanged) markNeedsLayout();
  }
}

class AlignedWordsCanvas extends LeafRenderObjectWidget {
  const AlignedWordsCanvas({
    required this.config,
    required this.wordStyle,
    required this.wavyWordIndexes,
    required this.wavyColor,
    super.key,
  });

  final AlignedWordsLayoutConfig config;
  final TextStyle wordStyle;
  final Set<int>? wavyWordIndexes;
  final Color wavyColor;

  @override
  RenderAlignedWordsCanvas createRenderObject(BuildContext context) =>
      RenderAlignedWordsCanvas(
        config: config,
        wordStyle: wordStyle,
        wavyWordIndexes: wavyWordIndexes,
        wavyColor: wavyColor,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderAlignedWordsCanvas renderObject,
  ) => renderObject.update(
    config: config,
    wordStyle: wordStyle,
    wavyWordIndexes: wavyWordIndexes,
    wavyColor: wavyColor,
  );
}

class RenderAlignedWordsCanvas extends RenderBox with _AlignedWordsLayoutMixin {
  RenderAlignedWordsCanvas({
    required AlignedWordsLayoutConfig config,
    required this._wordStyle,
    required this._wavyWordIndexes,
    required this._wavyColor,
  }) {
    _config = config;
    _syncTapRecognizer();
    _rebuildIpaPainters();
    _rebuildWordPainters();
  }

  TextStyle _wordStyle;
  Set<int>? _wavyWordIndexes;
  Color _wavyColor;
  final List<TextPainter> _wordPainters = [];

  void _disposeWordPainters() {
    for (final p in _wordPainters) {
      p.dispose();
    }
    _wordPainters.clear();
  }

  void _rebuildWordPainters() {
    _disposeWordPainters();
    final wavyStyle = _wordStyle.copyWith(
      decoration: TextDecoration.underline,
      decorationStyle: TextDecorationStyle.wavy,
      decorationColor: _wavyColor,
      decorationThickness: 1.5,
    );
    for (var i = 0; i < _config.words.length; i++) {
      final wavy = _wavyWordIndexes?.contains(i) ?? false;
      _wordPainters.add(
        TextPainter(
          text: TextSpan(
            text: _config.words[i].text,
            style: wavy ? wavyStyle : _wordStyle,
          ),
          textDirection: _config.textDirection,
          textScaler: _config.textScaler,
          maxLines: 1,
        )..layout(),
      );
    }
  }

  void update({
    required AlignedWordsLayoutConfig config,
    required TextStyle wordStyle,
    required Set<int>? wavyWordIndexes,
    required Color wavyColor,
  }) {
    final wordsChanged =
        _wordStyle != wordStyle ||
        _wavyColor != wavyColor ||
        !setEquals(_wavyWordIndexes, wavyWordIndexes) ||
        _config.textDirection != config.textDirection ||
        _config.textScaler != config.textScaler ||
        !identical(_config.words, config.words);
    _wordStyle = wordStyle;
    _wavyWordIndexes = wavyWordIndexes;
    _wavyColor = wavyColor;
    _applyConfig(config);
    if (wordsChanged) {
      _rebuildWordPainters();
      markNeedsLayout();
    }
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _attachActiveListenable();
  }

  @override
  void detach() {
    _detachActiveListenable();
    super.detach();
  }

  @override
  void dispose() {
    _disposeWordPainters();
    _disposeMixin();
    super.dispose();
  }

  @override
  void performLayout() {
    _slots = [
      for (var i = 0; i < _wordPainters.length; i++)
        _slotFor(i, _wordPainters[i].size),
    ];
    size = constraints.constrain(_arrangeSlots(_slots, constraints.maxWidth));
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final canvas = context.canvas;
    for (final slot in _slots) {
      _wordPainters[slot.wordIndex].paint(canvas, offset + slot.wordOffset);
    }
    _paintIpaAndUnderline(canvas, offset);
  }

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    config.label = _config.words.map((w) => w.text).join(' ');
    config.textDirection = _config.textDirection;
  }
}
