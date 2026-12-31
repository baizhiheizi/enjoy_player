import 'dart:async';

import 'package:enjoy_player/core/interaction/haptics.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/domain/transcript_constants.dart';
import 'package:enjoy_player/domain/transcript_line.dart';
import 'package:enjoy_player/features/dictation/domain/dictation_band_words.dart';
import 'package:enjoy_player/features/dictation/domain/dictation_models.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

class DictationBand extends StatefulWidget {
  const DictationBand({
    super.key,
    required this.lines,
    required this.fallbackReferenceText,
    required this.regionStartMs,
    required this.regionDurationMs,
    required this.currentPlaybackMs,
    required this.diffResult,
    this.prebuiltWords,
    this.activeIndexOverride,
    this.hasActiveIndexOverride = false,
    this.textStyle,
  });

  final List<TranscriptLine> lines;
  final String fallbackReferenceText;
  final int regionStartMs;
  final int regionDurationMs;
  final int currentPlaybackMs;
  final DictationDiffResult? diffResult;
  final List<DictationBandWord>? prebuiltWords;
  final int? activeIndexOverride;
  final bool hasActiveIndexOverride;
  final TextStyle? textStyle;

  @override
  State<DictationBand> createState() => _DictationBandState();
}

class _DictationBandState extends State<DictationBand> {
  Timer? _peekTimer;
  List<DictationBandWord>? _cachedBandWords;

  void _syncBandWords() {
    if (widget.diffResult != null || widget.prebuiltWords != null) {
      _cachedBandWords = widget.prebuiltWords;
      return;
    }
    _cachedBandWords = buildDictationBandWords(
      lines: widget.lines,
      fallbackReferenceText: widget.fallbackReferenceText,
      regionStartMs: widget.regionStartMs,
      regionDurationMs: widget.regionDurationMs,
    );
  }

  @override
  void initState() {
    super.initState();
    _syncBandWords();
  }

  @override
  void didUpdateWidget(covariant DictationBand oldWidget) {
    super.didUpdateWidget(oldWidget);
    final regionOrLinesChanged =
        oldWidget.regionStartMs != widget.regionStartMs ||
        oldWidget.regionDurationMs != widget.regionDurationMs ||
        oldWidget.fallbackReferenceText != widget.fallbackReferenceText ||
        !listEquals(oldWidget.lines, widget.lines);
    if (regionOrLinesChanged ||
        (oldWidget.diffResult == null && widget.diffResult != null)) {
      _peekTimer?.cancel();
      _peekTimer = null;
    }
    if (widget.prebuiltWords != null) {
      _cachedBandWords = widget.prebuiltWords;
    } else if (widget.diffResult != null) {
      _cachedBandWords = null;
    } else if (_cachedBandWords == null ||
        oldWidget.diffResult != null ||
        regionOrLinesChanged) {
      _syncBandWords();
    }
  }

  @override
  void dispose() {
    _peekTimer?.cancel();
    super.dispose();
  }

  void _startPeek() {
    Haptics.impactMedium(context);
    _peekTimer?.cancel();
    setState(() {
      _peekTimer = Timer(const Duration(seconds: kTapRevealHoldSeconds), () {
        if (!mounted) return;
        setState(() => _peekTimer = null);
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final diff = widget.diffResult;

    if (diff == null) {
      final bandWords =
          widget.prebuiltWords ??
          (_cachedBandWords ??= buildDictationBandWords(
            lines: widget.lines,
            fallbackReferenceText: widget.fallbackReferenceText,
            regionStartMs: widget.regionStartMs,
            regionDurationMs: widget.regionDurationMs,
          ));
      final activeIndex = widget.hasActiveIndexOverride
          ? widget.activeIndexOverride
          : findActiveDictationWordIndex(
              words: bandWords,
              currentPlaybackMs: widget.currentPlaybackMs,
            );

      if (_peekTimer != null) {
        final peekStyle =
            widget.textStyle ??
            Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 18);
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Semantics(
            button: true,
            onLongPress: _startPeek,
            onTap: _startPeek,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onLongPress: _startPeek,
              child: Text.rich(
                TextSpan(
                  children: [
                    for (var i = 0; i < bandWords.length; i++) ...[
                      if (i > 0) const TextSpan(text: ' '),
                      TextSpan(text: bandWords[i].text, style: peekStyle),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      }

      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Semantics(
          button: true,
          onLongPress: _startPeek,
          onTap: _startPeek,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onLongPress: _startPeek,
            child: Wrap(
              spacing: 6,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (var i = 0; i < bandWords.length; i++)
                  _buildMaskedWordBlock(
                    word: bandWords[i],
                    isActive: i == activeIndex,
                    isPast: activeIndex != null && i < activeIndex,
                    t: t,
                  ),
              ],
            ),
          ),
        ),
      );
    }

    final effectiveStyle =
        widget.textStyle ??
        (Theme.of(context).textTheme.titleMedium ??
                DefaultTextStyle.of(context).style)
            .copyWith(fontSize: 18);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text.rich(
            TextSpan(
              children: [
                for (var i = 0; i < diff.tokens.length; i++) ...[
                  if (i > 0) const TextSpan(text: ' '),
                  _buildDiffSpan(diff.tokens[i], effectiveStyle, t),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        _buildLegend(context, t, l10n),
      ],
    );
  }

  Widget _buildMaskedWordBlock({
    required DictationBandWord word,
    required bool isActive,
    required bool isPast,
    required EnjoyThemeTokens t,
  }) {
    Color bg;
    Border? border;

    if (isActive) {
      bg = t.originalSoft;
      border = Border.all(color: t.original, width: 1.5);
    } else if (isPast) {
      bg = t.originalSoft.withValues(alpha: 0.5);
    } else {
      bg = t.sunk;
    }

    return Container(
      width: word.blockWidth,
      height: 14,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(4),
        border: border,
      ),
    );
  }

  InlineSpan _buildDiffSpan(
    DictationDiffToken token,
    TextStyle baseStyle,
    EnjoyThemeTokens t,
  ) {
    switch (token.op) {
      case DictationWordDiffOp.correct:
        return TextSpan(
          text: token.word,
          style: baseStyle.copyWith(
            color: t.originalInk,
            fontWeight: FontWeight.w600,
          ),
        );
      case DictationWordDiffOp.missed:
        return WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 2),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: t.danger.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              '[${token.word}]',
              style: baseStyle.copyWith(
                color: t.danger,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        );
      case DictationWordDiffOp.extra:
        return WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 2),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: t.youSoft,
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              token.word,
              style: baseStyle.copyWith(
                color: t.youInk,
                decoration: TextDecoration.lineThrough,
                decorationColor: t.youInk,
              ),
            ),
          ),
        );
    }
  }

  Widget _buildLegend(
    BuildContext context,
    EnjoyThemeTokens t,
    AppLocalizations? l10n,
  ) {
    final tt = Theme.of(context).textTheme;
    return Wrap(
      spacing: 16,
      runSpacing: 6,
      children: [
        _legendItem(
          tt: tt,
          color: t.originalInk,
          label: l10n?.playerDictationLegendCorrect ?? 'Correct',
        ),
        _legendItem(
          tt: tt,
          color: t.danger,
          label: l10n?.playerDictationLegendMissed ?? 'Missed',
          bracket: true,
        ),
        _legendItem(
          tt: tt,
          color: t.youInk,
          label: l10n?.playerDictationLegendExtra ?? 'Extra',
          lineThrough: true,
        ),
      ],
    );
  }

  Widget _legendItem({
    required TextTheme tt,
    required Color color,
    required String label,
    bool bracket = false,
    bool lineThrough = false,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          bracket ? '[$label]' : label,
          style: tt.labelSmall?.copyWith(
            fontSize: 12,
            color: color,
            fontWeight: FontWeight.w500,
            decoration: lineThrough ? TextDecoration.lineThrough : null,
          ),
        ),
      ],
    );
  }
}
