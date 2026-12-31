/// Hero expression text for a focused Craft entry card, with optional
/// stacked per-word IPA and tappable flagged assessment words.
library;

import 'dart:async';

import 'package:azure_speech/azure_speech.dart';
import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/json/gated_json_decode.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/domain/subtitle/transcript_word_ipa.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_state.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_entry_ipa.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_entry_sentences.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_word_ipa_layer.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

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
    this.onTapSentence,
    this.feedback,
    this.phonemizeVariant,
    super.key,
  });

  final CraftEntryModel entry;
  final String text;
  final bool isWide;
  final bool showIpa;
  final CraftMiniEchoFeedback? feedback;
  final ValueChanged<int?> onTapFlaggedWord;
  final ValueChanged<Duration>? onTapSentence;
  final CraftPhonemizeFn? phonemizeVariant;

  @override
  State<CraftHeroExpressionText> createState() =>
      _CraftHeroExpressionTextState();
}

class _CraftHeroExpressionTextState extends State<CraftHeroExpressionText> {
  final List<TapGestureRecognizer> _recognizers = [];
  int _decodeGeneration = 0;

  @override
  void initState() {
    super.initState();
    _scheduleAsyncIpaWork();
  }

  @override
  void didUpdateWidget(covariant CraftHeroExpressionText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.entry.alignmentJson != widget.entry.alignmentJson ||
        oldWidget.entry.activeVariant != widget.entry.activeVariant ||
        oldWidget.entry.targetLanguage != widget.entry.targetLanguage ||
        oldWidget.text != widget.text ||
        oldWidget.showIpa != widget.showIpa ||
        oldWidget.feedback != widget.feedback ||
        (oldWidget.onTapSentence == null) != (widget.onTapSentence == null)) {
      _scheduleAsyncIpaWork();
    }
  }

  void _scheduleAsyncIpaWork() {
    final alignmentJson = widget.entry.alignmentJson;
    final needsLargeDecode =
        alignmentJson != null && alignmentJson.length > kGatedJsonDecodeChars;
    final needsNaturalIpa =
        needsLargeDecode &&
        widget.showIpa &&
        widget.entry.activeVariant == CraftVariant.natural;
    final needsSentences = needsLargeDecode && widget.onTapSentence != null;
    final needsVariantPhonemize =
        widget.showIpa &&
        widget.entry.activeVariant != CraftVariant.natural &&
        widget.text.trim().isNotEmpty &&
        peekOrDeriveCraftAlignedWordsForEntry(widget.entry, widget.feedback) ==
            null &&
        !hasCraftPhonemizedWordsCacheEntry(
          widget.entry.targetLanguage,
          widget.text,
        );
    if (!needsNaturalIpa && !needsSentences && !needsVariantPhonemize) return;
    final gen = ++_decodeGeneration;
    unawaited(() async {
      final futures = <Future<Object?>>[
        if (needsNaturalIpa)
          craftAlignedWordsForEntryGated(widget.entry, widget.feedback),
        if (needsSentences)
          craftAlignedSentencesForEntryGated(widget.entry, text: widget.text),
        if (needsVariantPhonemize)
          resolveCraftPhonemizedWords(
            widget.entry.targetLanguage,
            widget.text,
            phonemize: widget.phonemizeVariant,
          ),
      ];
      await Future.wait(futures);
      if (!mounted || gen != _decodeGeneration) return;
      setState(() {});
    }());
  }

  @override
  void dispose() {
    _decodeGeneration++;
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

  Duration? _sentenceOffsetForRange(
    List<CraftAlignedSentence> sentences,
    int start,
    int end,
  ) {
    for (final sentence in sentences) {
      if (start < sentence.end && end > sentence.start) {
        return sentence.startOffset;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final wordSize = widget.isWide ? 24.0 : 21.0;
    final azureWords = widget.feedback?.detail?.primaryNBest?.words ?? const [];
    final alignedWords = widget.showIpa
        ? (peekOrDeriveCraftAlignedWordsForEntry(
                widget.entry,
                widget.feedback,
              ) ??
              (widget.entry.activeVariant != CraftVariant.natural
                  ? peekCraftPhonemizedWords(
                      widget.entry.targetLanguage,
                      widget.text,
                    )
                  : null))
        : null;
    final sentences = widget.onTapSentence != null
        ? peekOrDeriveCraftAlignedSentencesForEntry(
            widget.entry,
            text: widget.text,
          )
        : const <CraftAlignedSentence>[];
    final sentenceTapsActive = sentences.length >= 2;

    if (alignedWords != null) {
      _trimUnusedRecognizers(0);
      final wordStyle = enjoyDisplayStyle(
        context,
        size: wordSize,
        color: t.ink,
        height: 1.25,
      );
      final ipaSize = widget.isWide ? 12.0 : 11.5;
      final azureIndices = matchAzureAssessmentWordIndices([
        for (final w in alignedWords) w.text,
      ], azureWords);
      final children = <Widget>[];
      var searchOffset = 0;
      for (var i = 0; i < alignedWords.length; i++) {
        final wordText = alignedWords[i].text;
        Duration? sentenceOffset;
        if (sentenceTapsActive) {
          final found = widget.text.indexOf(wordText, searchOffset);
          if (found >= 0) {
            sentenceOffset = _sentenceOffsetForRange(
              sentences,
              found,
              found + wordText.length,
            );
            searchOffset = found + wordText.length;
          }
        }
        children.add(
          _buildAlignedWord(
            context: context,
            t: t,
            wordText: wordText,
            ipa: wordIpaSpelling(alignedWords[i]),
            wordStyle: wordStyle,
            ipaSize: ipaSize,
            flagged: azureIndices[i] != null
                ? _isAzureWordFlagged(azureWords[azureIndices[i]!])
                : (azureWords.isEmpty && _isFlagged(_lookupWord(wordText))),
            azureWordIndex: azureIndices[i],
            sentenceOffset: sentenceOffset,
          ),
        );
      }
      return SelectionArea(
        child: Wrap(
          spacing: widget.isWide ? 10 : 8,
          runSpacing: 12,
          children: children,
        ),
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
      if (!sentenceTapsActive) {
        _trimUnusedRecognizers(0);
        return SelectableText(widget.text, style: baseStyle);
      }
      final spans = <InlineSpan>[];
      var recognizerCount = 0;
      var cursor = 0;
      for (final sentence in sentences) {
        if (sentence.start > cursor) {
          spans.add(
            TextSpan(
              text: widget.text.substring(cursor, sentence.start),
              style: baseStyle,
            ),
          );
        }
        final recognizer = _acquireRecognizer(
          recognizerCount++,
          () => widget.onTapSentence!(sentence.startOffset),
        );
        spans.add(
          TextSpan(
            text: sentence.text,
            recognizer: recognizer,
            style: baseStyle,
          ),
        );
        cursor = sentence.end;
      }
      if (cursor < widget.text.length) {
        spans.add(
          TextSpan(text: widget.text.substring(cursor), style: baseStyle),
        );
      }
      _trimUnusedRecognizers(recognizerCount);
      return SelectableText.rich(TextSpan(children: spans));
    }

    final spans = <InlineSpan>[];
    var recognizerCount = 0;
    if (azureWords.isNotEmpty) {
      final segmented = segmentCraftSurfaceForAzure(
        widget.text,
        azureWords,
        forIpaWrap: false,
      );
      var offset = 0;
      for (final seg in segmented) {
        final segStart = offset;
        final segEnd = offset + seg.text.length;
        offset = segEnd;
        final azureIdx = seg.azureWordIndex;
        final flagged =
            azureIdx != null && _isAzureWordFlagged(azureWords[azureIdx]);
        final sentenceOffset = sentenceTapsActive && seg.text.trim().isNotEmpty
            ? _sentenceOffsetForRange(sentences, segStart, segEnd)
            : null;
        recognizerCount = _appendTokenSpan(
          spans,
          text: seg.text,
          baseStyle: baseStyle,
          t: t,
          flagged: flagged,
          azureWordIndex: azureIdx,
          sentenceOffset: sentenceOffset,
          recognizerCount: recognizerCount,
        );
      }
      _trimUnusedRecognizers(recognizerCount);
      return SelectableText.rich(TextSpan(children: spans));
    }

    var offset = 0;
    for (final match in _annotatedTokenPattern.allMatches(widget.text)) {
      final token = match.group(0)!;
      final tokenStart = match.start;
      final tokenEnd = match.end;
      offset = tokenEnd;
      final flagged = _isFlagged(_lookupWord(token));
      final sentenceOffset = sentenceTapsActive && token.trim().isNotEmpty
          ? _sentenceOffsetForRange(sentences, tokenStart, tokenEnd)
          : null;
      recognizerCount = _appendTokenSpan(
        spans,
        text: token,
        baseStyle: baseStyle,
        t: t,
        flagged: flagged,
        azureWordIndex: null,
        sentenceOffset: sentenceOffset,
        recognizerCount: recognizerCount,
      );
    }
    if (offset < widget.text.length) {
      spans.add(
        TextSpan(text: widget.text.substring(offset), style: baseStyle),
      );
    }
    _trimUnusedRecognizers(recognizerCount);
    return SelectableText.rich(TextSpan(children: spans));
  }

  int _appendTokenSpan(
    List<InlineSpan> spans, {
    required String text,
    required TextStyle baseStyle,
    required EnjoyThemeTokens t,
    required bool flagged,
    required int? azureWordIndex,
    required Duration? sentenceOffset,
    required int recognizerCount,
  }) {
    if (flagged) {
      final recognizer = _acquireRecognizer(
        recognizerCount,
        () => widget.onTapFlaggedWord(azureWordIndex),
      );
      spans.add(
        TextSpan(
          text: text,
          recognizer: recognizer,
          style: baseStyle.copyWith(
            decoration: TextDecoration.underline,
            decorationStyle: TextDecorationStyle.wavy,
            decorationColor: t.you,
            decorationThickness: 2,
          ),
        ),
      );
      return recognizerCount + 1;
    }
    if (sentenceOffset != null) {
      final recognizer = _acquireRecognizer(
        recognizerCount,
        () => widget.onTapSentence!(sentenceOffset),
      );
      spans.add(TextSpan(text: text, recognizer: recognizer, style: baseStyle));
      return recognizerCount + 1;
    }
    spans.add(TextSpan(text: text, style: baseStyle));
    return recognizerCount;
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
    Duration? sentenceOffset,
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
          SelectionContainer.disabled(
            child: Padding(
              padding: const EdgeInsetsDirectional.only(top: 3, start: 1),
              child: Text(
                ipa,
                softWrap: true,
                style: transcriptIpaTextStyle(
                  wordStyle,
                  flagged ? t.youInk : t.ink3.withValues(alpha: 0.85),
                  fontSize: ipaSize,
                ),
              ),
            ),
          ),
      ],
    );
    if (flagged) {
      return EnjoyPressable(
        onTap: () => widget.onTapFlaggedWord(azureWordIndex),
        borderRadius: BorderRadius.circular(t.radiusXs),
        child: column,
      );
    }
    if (sentenceOffset != null && widget.onTapSentence != null) {
      return EnjoyPressable(
        onTap: () => widget.onTapSentence!(sentenceOffset),
        borderRadius: BorderRadius.circular(t.radiusXs),
        child: column,
      );
    }
    return column;
  }
}
