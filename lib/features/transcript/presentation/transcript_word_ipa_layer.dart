/// Stacked English + IPA word columns (Enjoy web AlignedWord layout).
library;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/data/subtitle/transcript_line.dart';
import 'package:enjoy_player/data/subtitle/transcript_word_ipa.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_line_selection_toolbar.dart';

final Expando<bool> _transcriptWordsHavePhonesCache = Expando<bool>(
  'transcriptWordsHavePhones',
);

@visibleForTesting
int transcriptWordsHavePhonesScanCount = 0;

/// Whether [words] carry any displayable phone labels.
bool transcriptWordsHavePhones(List<TranscriptWord>? words) {
  if (words == null || words.isEmpty) return false;
  final cached = _transcriptWordsHavePhonesCache[words];
  if (cached != null) return cached;
  transcriptWordsHavePhonesScanCount++;
  var hasPhones = false;
  for (final w in words) {
    if (wordIpaSpelling(w) != null) {
      hasPhones = true;
      break;
    }
  }
  _transcriptWordsHavePhonesCache[words] = hasPhones;
  return hasPhones;
}

/// IPA style: Noto Sans so IPA Extensions rasterize (Source Serif 4 cannot).
TextStyle transcriptIpaTextStyle(
  TextStyle bodyStyle,
  Color color, {
  double? fontSize,
}) {
  return TextStyle(
    fontFamily: kNotoSansFamily,
    fontSize: fontSize ?? (bodyStyle.fontSize ?? 16) * 0.75,
    height: 1.15,
    fontWeight: FontWeight.w400,
    color: color,
  );
}

const double _kWordGapEm = 0.26;

/// Wrap of per-word columns: orthography on top, optional IPA underneath.
///
/// [onIpaTap] is invoked with the word index when the learner taps that
/// word's IPA label (seek-and-play). Orthography hits are not handled here
/// so selectable lookup / line InkWell keep working.
class TranscriptAlignedWords extends StatelessWidget {
  const TranscriptAlignedWords({
    required this.words,
    required this.wordStyle,
    required this.ipaStyle,
    required this.defaultColor,
    required this.emphasize,
    this.activeWordIndex,
    this.activeWordIndexListenable,
    this.activeUnderlineColor,
    this.wavyWordIndexes,
    this.runSpacing = 8,
    this.onIpaTap,
    this.selectable = false,
    this.onTap,
    this.onLookupRequested,
    super.key,
  });

  final List<TranscriptWord> words;
  final TextStyle wordStyle;
  final TextStyle ipaStyle;
  final Color defaultColor;
  final bool emphasize;
  final int? activeWordIndex;
  final ValueListenable<int?>? activeWordIndexListenable;
  final Color? activeUnderlineColor;

  /// Vertical gap between wrapped word rows.
  final double runSpacing;

  /// Word indexes that draw the wavy you-colored mispronunciation underline
  /// (assessment feedback, D3.8).
  final Set<int>? wavyWordIndexes;

  /// When set, tapping IPA for that word index calls this.
  final ValueChanged<int>? onIpaTap;

  /// Whether orthography words are wrapped in a unified selection surface.
  final bool selectable;

  final VoidCallback? onTap;
  final ValueChanged<String>? onLookupRequested;

  @override
  Widget build(BuildContext context) {
    final activeColor =
        activeUnderlineColor ?? Theme.of(context).colorScheme.primary;
    final resolvedWordStyle = wordStyle.copyWith(
      color: emphasize ? defaultColor : wordStyle.color ?? defaultColor,
    );
    final wrap = Wrap(
      spacing: (wordStyle.fontSize ?? 16) * _kWordGapEm,
      runSpacing: runSpacing,
      children: [
        for (var i = 0; i < words.length; i++)
          _AlignedWordColumn(
            key: ValueKey('aligned-word-$i'),
            wordIndex: i,
            text: words[i].text,
            ipa: wordIpaSpelling(words[i]),
            wordStyle: resolvedWordStyle,
            ipaStyle: ipaStyle,
            activeWordIndex: activeWordIndex,
            activeWordIndexListenable: activeWordIndexListenable,
            activeUnderlineColor: activeColor,
            wavy: wavyWordIndexes?.contains(i) ?? false,
            selectable: selectable,
            onIpaTap: onIpaTap,
          ),
      ],
    );
    if (!selectable) return wrap;
    return TranscriptWordSelectionArea(
      onTap: onTap,
      onLookupRequested: onLookupRequested,
      child: wrap,
    );
  }
}

class _AlignedWordColumn extends StatelessWidget {
  const _AlignedWordColumn({
    required this.wordIndex,
    required this.text,
    required this.ipa,
    required this.wordStyle,
    required this.ipaStyle,
    required this.activeWordIndex,
    required this.activeWordIndexListenable,
    required this.activeUnderlineColor,
    required this.selectable,
    this.onIpaTap,
    this.wavy = false,
    super.key,
  });

  final int wordIndex;
  final String text;
  final String? ipa;
  final TextStyle wordStyle;
  final TextStyle ipaStyle;
  final int? activeWordIndex;
  final ValueListenable<int?>? activeWordIndexListenable;
  final Color activeUnderlineColor;
  final bool selectable;
  final bool wavy;
  final ValueChanged<int>? onIpaTap;

  @override
  Widget build(BuildContext context) {
    final orthography = Text(
      text,
      style: wavy
          ? wordStyle.copyWith(
              decoration: TextDecoration.underline,
              decorationStyle: TextDecorationStyle.wavy,
              decorationColor: EnjoyThemeTokens.of(context).you,
              decorationThickness: 1.5,
            )
          : wordStyle,
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (activeWordIndex == null && activeWordIndexListenable == null)
          orthography
        else
          _WordActiveUnderline(
            wordIndex: wordIndex,
            activeWordIndex: activeWordIndex,
            activeWordIndexListenable: activeWordIndexListenable,
            activeUnderlineColor: activeUnderlineColor,
            child: orthography,
          ),
        if (ipa != null && ipa!.isNotEmpty)
          () {
            final ipaWidget = GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onIpaTap == null ? null : () => onIpaTap!(wordIndex),
              child: Padding(
                padding: const EdgeInsetsDirectional.only(top: 2, start: 1),
                child: ExcludeSemantics(
                  child: Text(ipa!, style: ipaStyle, maxLines: 1),
                ),
              ),
            );
            return selectable
                ? SelectionContainer.disabled(child: ipaWidget)
                : ipaWidget;
          }(),
      ],
    );
  }
}

class _WordActiveUnderline extends StatefulWidget {
  const _WordActiveUnderline({
    required this.wordIndex,
    required this.activeWordIndex,
    required this.activeWordIndexListenable,
    required this.activeUnderlineColor,
    required this.child,
  });

  final int wordIndex;
  final int? activeWordIndex;
  final ValueListenable<int?>? activeWordIndexListenable;
  final Color activeUnderlineColor;
  final Widget child;

  @override
  State<_WordActiveUnderline> createState() => _WordActiveUnderlineState();
}

class _WordActiveUnderlineState extends State<_WordActiveUnderline> {
  late bool _isActive = _computeActive();

  bool _computeActive() {
    final current =
        widget.activeWordIndexListenable?.value ?? widget.activeWordIndex;
    return current == widget.wordIndex;
  }

  void _onTick() {
    final next = _computeActive();
    if (next != _isActive) {
      setState(() => _isActive = next);
    }
  }

  @override
  void initState() {
    super.initState();
    widget.activeWordIndexListenable?.addListener(_onTick);
  }

  @override
  void didUpdateWidget(_WordActiveUnderline oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(
      oldWidget.activeWordIndexListenable,
      widget.activeWordIndexListenable,
    )) {
      oldWidget.activeWordIndexListenable?.removeListener(_onTick);
      widget.activeWordIndexListenable?.addListener(_onTick);
    }
    _isActive = _computeActive();
  }

  @override
  void dispose() {
    widget.activeWordIndexListenable?.removeListener(_onTick);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: _isActive ? widget.activeUnderlineColor : Colors.transparent,
            width: 2,
          ),
        ),
      ),
      child: widget.child,
    );
  }
}
