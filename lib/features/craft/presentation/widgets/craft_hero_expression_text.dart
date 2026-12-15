/// Hero expression text for a focused Craft entry card, with optional
/// stacked per-word IPA and tappable flagged assessment words.
library;

import 'package:azure_speech/azure_speech.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/data/subtitle/transcript_word_ipa.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_state.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_entry_ipa.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_word_ipa_layer.dart';

final RegExp _annotatedTokenPattern = RegExp(
  r"([\p{L}\p{N}]+(?:['’][\p{L}\p{N}]+)*|\s+|[^\p{L}\p{N}\s]+)",
  unicode: true,
);

class CraftHeroExpressionText extends StatefulWidget {
  const CraftHeroExpressionText({
    required this.entry,
    required this.text,
    required this.isWide,
    required this.showIpa,
    required this.onTapFlaggedWord,
    this.feedback,
    super.key,
  });

  final CraftEntryModel entry;
  final String text;
  final bool isWide;
  final bool showIpa;
  final CraftMiniEchoFeedback? feedback;
  final ValueChanged<int?> onTapFlaggedWord;

  @override
  State<CraftHeroExpressionText> createState() =>
      _CraftHeroExpressionTextState();
}

class _CraftHeroExpressionTextState extends State<CraftHeroExpressionText> {
  final List<TapGestureRecognizer> _recognizers = [];

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  void _disposeRecognizers() {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
  }

  TapGestureRecognizer _acquireRecognizer(int index, VoidCallback onTap) {
    final TapGestureRecognizer recognizer;
    if (index < _recognizers.length) {
      recognizer = _recognizers[index];
    } else {
      recognizer = TapGestureRecognizer();
      _recognizers.add(recognizer);
    }
    recognizer.onTap = onTap;
    return recognizer;
  }

  void _trimUnusedRecognizers(int usedCount) {
    while (_recognizers.length > usedCount) {
      _recognizers.removeLast().dispose();
    }
  }

  ({double accuracy, String errorType})? _lookupWord(String token) {
    final wordsMap = widget.feedback?.wordScores;
    if (wordsMap == null || wordsMap.isEmpty) return null;
    final raw = token.toLowerCase();
    final direct = wordsMap[raw];
    if (direct != null) return direct;
    final norm = normalizeCraftWord(token);
    if (norm.isEmpty) return null;
    return wordsMap[norm];
  }

  bool _isFlaggedMetrics(double accuracy, String errorType) =>
      accuracy < 75 ||
      errorType == 'Mispronunciation' ||
      errorType == 'Omission';

  bool _isFlagged(({double accuracy, String errorType})? match) {
    return match != null && _isFlaggedMetrics(match.accuracy, match.errorType);
  }

  bool _isAzureWordFlagged(AzureWordAssessment word) => _isFlaggedMetrics(
    word.pronunciationAssessment.accuracyScore,
    word.pronunciationAssessment.errorType,
  );

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final wordSize = widget.isWide ? 24.0 : 21.0;
    final azureWords = widget.feedback?.detail?.primaryNBest?.words ?? const [];
    final alignedWords = widget.showIpa
        ? craftAlignedWordsForEntry(widget.entry, widget.feedback)
        : null;

    if (alignedWords != null) {
      _trimUnusedRecognizers(0);
      final wordStyle = enjoyDisplayStyle(
        context,
        size: wordSize,
        color: t.ink,
        height: 1.25,
      );
      final ipaSize = widget.isWide ? 12.5 : 11.5;
      final azureIndices = matchAzureAssessmentWordIndices([
        for (final w in alignedWords) w.text,
      ], azureWords);
      return Wrap(
        spacing: wordSize * 0.26,
        runSpacing: 10,
        children: [
          for (var i = 0; i < alignedWords.length; i++)
            _buildAlignedWord(
              context: context,
              t: t,
              wordText: alignedWords[i].text,
              ipa: wordIpaSpelling(alignedWords[i]),
              wordStyle: wordStyle,
              ipaSize: ipaSize,
              flagged: azureIndices[i] != null
                  ? _isAzureWordFlagged(azureWords[azureIndices[i]!])
                  : (azureWords.isEmpty &&
                        _isFlagged(_lookupWord(alignedWords[i].text))),
              azureWordIndex: azureIndices[i],
            ),
        ],
      );
    }

    final baseStyle = enjoyDisplayStyle(
      context,
      size: wordSize,
      color: t.ink,
      height: 1.38,
    );
    final wordsMap = widget.feedback?.wordScores;
    if (azureWords.isEmpty && (wordsMap == null || wordsMap.isEmpty)) {
      _trimUnusedRecognizers(0);
      return SelectableText(widget.text, style: baseStyle);
    }

    final spans = <InlineSpan>[];
    var recognizerCount = 0;
    if (azureWords.isNotEmpty) {
      final segmented = segmentCraftSurfaceForAzure(
        widget.text,
        azureWords,
        forIpaWrap: false,
      );
      for (final seg in segmented) {
        final azureIdx = seg.azureWordIndex;
        final flagged =
            azureIdx != null && _isAzureWordFlagged(azureWords[azureIdx]);
        if (flagged) {
          final recognizer = _acquireRecognizer(
            recognizerCount++,
            () => widget.onTapFlaggedWord(azureIdx),
          );
          spans.add(
            TextSpan(
              text: seg.text,
              recognizer: recognizer,
              style: baseStyle.copyWith(
                decoration: TextDecoration.underline,
                decorationStyle: TextDecorationStyle.wavy,
                decorationColor: t.you,
                decorationThickness: 2,
              ),
            ),
          );
        } else {
          spans.add(TextSpan(text: seg.text, style: baseStyle));
        }
      }
      _trimUnusedRecognizers(recognizerCount);
      return SelectableText.rich(TextSpan(children: spans));
    }

    final tokens = _annotatedTokenPattern
        .allMatches(widget.text)
        .map((m) => m.group(0)!)
        .toList(growable: false);
    for (final token in tokens) {
      final flagged = _isFlagged(_lookupWord(token));
      if (flagged) {
        final recognizer = _acquireRecognizer(
          recognizerCount++,
          () => widget.onTapFlaggedWord(null),
        );
        spans.add(
          TextSpan(
            text: token,
            recognizer: recognizer,
            style: baseStyle.copyWith(
              decoration: TextDecoration.underline,
              decorationStyle: TextDecorationStyle.wavy,
              decorationColor: t.you,
              decorationThickness: 2,
            ),
          ),
        );
      } else {
        spans.add(TextSpan(text: token, style: baseStyle));
      }
    }
    _trimUnusedRecognizers(recognizerCount);
    return SelectableText.rich(TextSpan(children: spans));
  }

  Widget _buildAlignedWord({
    required BuildContext context,
    required EnjoyThemeTokens t,
    required String wordText,
    required String? ipa,
    required TextStyle wordStyle,
    required double ipaSize,
    required bool flagged,
    required int? azureWordIndex,
  }) {
    final column = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          wordText,
          style: flagged
              ? wordStyle.copyWith(
                  decoration: TextDecoration.underline,
                  decorationStyle: TextDecorationStyle.wavy,
                  decorationColor: t.you,
                  decorationThickness: 1.8,
                )
              : wordStyle,
        ),
        if (ipa != null && ipa.isNotEmpty)
          Padding(
            padding: const EdgeInsetsDirectional.only(top: 2, start: 1),
            child: Text(
              ipa,
              maxLines: 1,
              style: transcriptIpaTextStyle(
                wordStyle,
                flagged ? t.youInk : t.ink3,
                fontSize: ipaSize,
              ),
            ),
          ),
      ],
    );
    if (!flagged) return column;
    return EnjoyPressable(
      onTap: () => widget.onTapFlaggedWord(azureWordIndex),
      borderRadius: BorderRadius.circular(t.radiusXs),
      child: column,
    );
  }
}
