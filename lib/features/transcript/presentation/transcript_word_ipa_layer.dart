/// Compact stacked orthography + IPA word renderer backed by custom render
/// boxes so aligned cues avoid per-word [Wrap]/[Column] widget explosions.
library;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/domain/transcript_line.dart';
import 'package:enjoy_player/domain/subtitle/transcript_word_ipa.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_line_selection_toolbar.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_word_ipa_render.dart';

export 'package:enjoy_player/features/transcript/presentation/transcript_word_ipa_render.dart'
    show
        AlignedWordDebugEntry,
        AlignedWordsLayoutConfig,
        RenderAlignedWordsCanvas,
        RenderSelectableAlignedWords;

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

/// IPA style: Noto Sans so IPA Extensions rasterize.
TextStyle transcriptIpaTextStyle(
  TextStyle bodyStyle,
  Color color, {
  double? fontSize,
}) {
  return bodyStyle.copyWith(
    fontFamily: kNotoSansFamily,
    fontSize: fontSize ?? (bodyStyle.fontSize ?? 16) * 0.75,
    height: 1.15,
    fontWeight: FontWeight.w400,
    letterSpacing: 0,
    color: color,
  );
}

const double _kWordGapEm = 0.26;

/// Renders aligned orthography words with optional stacked IPA labels underneath.
///
/// Non-selectable cues render in a single [LeafRenderObjectWidget]. Selectable
/// cues keep one orthography [Text] per word inside [TranscriptWordSelectionArea]
/// while painting IPA labels and active-word underlines outside selection.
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
  final double runSpacing;
  final Set<int>? wavyWordIndexes;
  final ValueChanged<int>? onIpaTap;
  final bool selectable;
  final VoidCallback? onTap;
  final ValueChanged<String>? onLookupRequested;

  @override
  Widget build(BuildContext context) {
    final activeColor =
        activeUnderlineColor ?? Theme.of(context).colorScheme.primary;
    final wavyColor = EnjoyThemeTokens.of(context).you;
    final resolvedWordStyle = wordStyle.copyWith(
      color: emphasize ? defaultColor : wordStyle.color ?? defaultColor,
    );
    final config = AlignedWordsLayoutConfig(
      words: words,
      ipaStyle: ipaStyle,
      activeWordIndex: activeWordIndex,
      activeWordIndexListenable: activeWordIndexListenable,
      activeUnderlineColor: activeColor,
      spacing: (wordStyle.fontSize ?? 16) * _kWordGapEm,
      runSpacing: runSpacing,
      textDirection: Directionality.maybeOf(context) ?? TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
      onIpaTap: onIpaTap,
    );

    if (!selectable) {
      return AlignedWordsCanvas(
        config: config,
        wordStyle: resolvedWordStyle,
        wavyWordIndexes: wavyWordIndexes,
        wavyColor: wavyColor,
      );
    }

    final wavyStyle = resolvedWordStyle.copyWith(
      decoration: TextDecoration.underline,
      decorationStyle: TextDecorationStyle.wavy,
      decorationColor: wavyColor,
      decorationThickness: 1.5,
    );
    return TranscriptWordSelectionArea(
      onTap: onTap,
      onLookupRequested: onLookupRequested,
      child: SelectableAlignedWords(
        config: config,
        children: [
          for (var i = 0; i < words.length; i++)
            Text(
              words[i].text,
              style: (wavyWordIndexes?.contains(i) ?? false)
                  ? wavyStyle
                  : resolvedWordStyle,
            ),
        ],
      ),
    );
  }
}
