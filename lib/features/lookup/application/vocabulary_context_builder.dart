/// Builds transcript context for lookup AI and vocabulary persistence.
library;

import 'dart:math' as math;

import 'package:enjoy_player/core/utils/text_normalization.dart';
import 'package:enjoy_player/data/subtitle/subtitle_markup_parser.dart';
import 'package:enjoy_player/data/subtitle/transcript_line.dart';
import 'package:enjoy_player/features/lookup/application/sentence_boundaries.dart';
import 'package:enjoy_player/features/player/application/echo_mode_provider.dart';
import 'package:enjoy_player/features/transcript/data/transcript_timeline_codec.dart';

/// Resolved context span: joined text plus inclusive line indexes.
typedef VocabularyContextSpan = ({
  String text,
  int startLineIndex,
  int endLineIndex,
});

/// How many cues to walk backward/forward from the seed line when searching
/// for sentence boundaries, and the hard cap when the transcript has no
/// punctuation (so context never becomes the full echo / transcript).
const int kVocabularyContextLineRadius = 3;

String plainCueText(String raw) {
  return collapseWhitespace(raw.replaceAll(tagStripRegExp, ''));
}

({int startArrayIndex, int endArrayIndex}) expandContextLines(
  int startArrayIndex,
  int endArrayIndex,
  int lineCount, {
  int radius = kVocabularyContextLineRadius,
}) {
  var expandedStart = startArrayIndex;
  var expandedEnd = endArrayIndex;

  final backwardExpansion = math.min(radius, startArrayIndex);
  for (var i = 0; i < backwardExpansion; i++) {
    if (expandedStart > 0) expandedStart--;
  }

  final forwardExpansion = math.min(radius, lineCount - 1 - endArrayIndex);
  for (var i = 0; i < forwardExpansion; i++) {
    if (expandedEnd < lineCount - 1) expandedEnd++;
  }

  return (startArrayIndex: expandedStart, endArrayIndex: expandedEnd);
}

/// True when [text] contains more than one sentence (or a sentence plus more).
bool isMoreThanOneSentence(String text, String primaryLanguage) {
  final boundaries = getSentenceBoundaries(text, primaryLanguage);
  if (boundaries.length >= 2) return true;
  if (boundaries.length == 1) {
    return text.substring(boundaries.first).trim().isNotEmpty;
  }
  return false;
}

/// Resolves context text and the inclusive cue line range used to build it.
///
/// Rules:
/// 1. Seed: the tapped cue ([seedLineIndex]) when valid, else the
///    position-active cue, else the echo start. Playback position alone
///    mis-seeds in echo mode, where the loop parks playback at the cue
///    boundary.
/// 2. Prefer a **complete sentence** containing the seed cue.
/// 3. If echo is active, the seed lies inside the echo region, and the region
///    itself is **more than one sentence**, use the full echo region (do not
///    shrink to a single sentence).
/// 4. Expansion / no-punctuation fallback is always seeded from a **single**
///    cue and capped at ±[kVocabularyContextLineRadius] lines — never the
///    unbounded echo window or full transcript.
VocabularyContextSpan? resolveVocabularyContextSpan({
  required List<TranscriptLine> lines,
  required EchoState echo,
  required double currentTimeSeconds,
  required String primaryLanguage,
  int? seedLineIndex,
}) {
  if (lines.isEmpty) return null;

  final echoValid =
      echo.active &&
      echo.startLineIndex >= 0 &&
      echo.endLineIndex >= 0 &&
      echo.startLineIndex < lines.length &&
      echo.endLineIndex < lines.length &&
      echo.startLineIndex <= echo.endLineIndex;

  final tappedValid =
      seedLineIndex != null &&
      seedLineIndex >= 0 &&
      seedLineIndex < lines.length;
  final activeIdx = transcriptActiveIndex(lines, currentTimeSeconds);
  final seedIdx = tappedValid
      ? seedLineIndex
      : activeIdx >= 0
      ? activeIdx
      : (echoValid ? echo.startLineIndex : -1);
  if (seedIdx < 0) return null;

  if (echoValid &&
      seedIdx >= echo.startLineIndex &&
      seedIdx <= echo.endLineIndex) {
    final echoText = _joinLines(lines, echo.startLineIndex, echo.endLineIndex);
    if (echoText != null && isMoreThanOneSentence(echoText, primaryLanguage)) {
      return (
        text: echoText,
        startLineIndex: echo.startLineIndex,
        endLineIndex: echo.endLineIndex,
      );
    }
  }

  final expanded = expandContextLines(seedIdx, seedIdx, lines.length);
  final expStart = expanded.startArrayIndex;
  final expEnd = expanded.endArrayIndex;
  final windowCount = expEnd - expStart + 1;
  final plains = List<String>.filled(windowCount, '');
  for (var i = 0; i < windowCount; i++) {
    plains[i] = plainCueText(lines[expStart + i].text);
  }

  final expandedText = plains.join(' ');
  if (expandedText.isEmpty) return null;

  final sentenceBoundaries = getSentenceBoundaries(
    expandedText,
    primaryLanguage,
  );

  if (sentenceBoundaries.isEmpty) {
    return _spanFromPlains(plains, expStart, 0, windowCount - 1);
  }

  var charIndex = 0;
  final lineCharPositions = <({int start, int end, int lineIndex})>[];
  for (var i = 0; i < windowCount; i++) {
    final lineStart = charIndex;
    charIndex += plains[i].length;
    final lineEnd = charIndex;
    lineCharPositions.add((
      start: lineStart,
      end: lineEnd,
      lineIndex: expStart + i,
    ));
    if (i < windowCount - 1) {
      charIndex += 1;
    }
  }

  final baseLineIndex = seedIdx - expStart;
  if (baseLineIndex < 0 || baseLineIndex >= lineCharPositions.length) {
    return _spanFromPlains(plains, expStart, 0, windowCount - 1);
  }

  final baseStartCharIndex = lineCharPositions[baseLineIndex].start;
  final baseEndCharIndex = lineCharPositions[baseLineIndex].end;

  var sentenceStartCharIndex = 0;
  var sentenceEndCharIndex = expandedText.length;

  var prevBoundary = 0;
  for (var i = 0; i < sentenceBoundaries.length; i++) {
    if (sentenceBoundaries[i] > baseStartCharIndex) {
      sentenceStartCharIndex = prevBoundary;
      break;
    }
    prevBoundary = sentenceBoundaries[i];
  }
  if (baseStartCharIndex >= sentenceBoundaries.last) {
    sentenceStartCharIndex = sentenceBoundaries.last;
  }

  for (var i = 0; i < sentenceBoundaries.length; i++) {
    if (sentenceBoundaries[i] >= baseEndCharIndex) {
      sentenceEndCharIndex = sentenceBoundaries[i];
      break;
    }
  }
  if (baseEndCharIndex > sentenceBoundaries.last) {
    sentenceEndCharIndex = sentenceBoundaries.last;
  }

  var contextStartLineIndex = expStart;
  var contextEndLineIndex = expEnd;

  for (var i = 0; i < lineCharPositions.length; i++) {
    final pos = lineCharPositions[i];
    final lineRangeEnd = i < lineCharPositions.length - 1
        ? lineCharPositions[i + 1].start
        : pos.end + 1;
    if (pos.start <= sentenceStartCharIndex &&
        sentenceStartCharIndex < lineRangeEnd) {
      contextStartLineIndex = pos.lineIndex;
      break;
    }
  }

  for (var i = lineCharPositions.length - 1; i >= 0; i--) {
    final pos = lineCharPositions[i];
    final lineRangeEnd = i < lineCharPositions.length - 1
        ? lineCharPositions[i + 1].start
        : pos.end + 1;
    if (pos.start < sentenceEndCharIndex &&
        sentenceEndCharIndex <= lineRangeEnd) {
      contextEndLineIndex = pos.lineIndex;
      break;
    }
  }

  if (contextStartLineIndex < 0) {
    contextStartLineIndex = expStart;
  }
  if (contextEndLineIndex >= lines.length) {
    contextEndLineIndex = expEnd;
  }
  if (contextStartLineIndex > contextEndLineIndex) {
    return _spanFromPlains(plains, expStart, 0, windowCount - 1);
  }

  final endExclusive = math.min(contextEndLineIndex + 1, lines.length);
  if (contextStartLineIndex < 0 || contextStartLineIndex >= endExclusive) {
    return _spanFromPlains(plains, expStart, 0, windowCount - 1);
  }

  final firstIdx = contextStartLineIndex - expStart;
  final lastIdx = contextEndLineIndex - expStart;
  final text = _joinPlainRange(plains, firstIdx, lastIdx);
  if (text == null) {
    return _spanFromPlains(plains, expStart, 0, windowCount - 1);
  }
  return (
    text: text,
    startLineIndex: contextStartLineIndex,
    endLineIndex: contextEndLineIndex,
  );
}

VocabularyContextSpan? _spanFromPlains(
  List<String> plains,
  int windowStart,
  int firstIdx,
  int lastIdx,
) {
  final text = _joinPlainRange(plains, firstIdx, lastIdx);
  if (text == null) return null;
  return (
    text: text,
    startLineIndex: windowStart + firstIdx,
    endLineIndex: windowStart + lastIdx,
  );
}

String? _joinPlainRange(List<String> plains, int firstIdx, int lastIdx) {
  if (firstIdx < 0 || lastIdx >= plains.length || firstIdx > lastIdx) {
    return null;
  }
  final buf = StringBuffer();
  for (var i = firstIdx; i <= lastIdx; i++) {
    if (i > firstIdx) buf.write(' ');
    buf.write(plains[i]);
  }
  final s = buf.toString().trim();
  return s.isEmpty ? null : s;
}

String? _joinLines(List<TranscriptLine> lines, int start, int end) {
  if (start < 0 || end >= lines.length || start > end) return null;
  final buf = StringBuffer();
  for (var i = start; i <= end; i++) {
    if (i > start) buf.write(' ');
    buf.write(plainCueText(lines[i].text));
  }
  final s = buf.toString().trim();
  return s.isEmpty ? null : s;
}
