/// Unicode surface normalization and Azure assessment word segmentation for
/// Craft entries.
library;

import 'dart:math' as math;

import 'package:azure_speech/azure_speech.dart';

import 'package:enjoy_player/core/cache/lru_store.dart';
import 'package:enjoy_player/core/utils/list_equality.dart';

final RegExp _stripNonWordPattern = RegExp(r'[^\p{L}\p{N}]', unicode: true);
final RegExp _cjkOrKanaPattern = RegExp(
  r'[\p{Script=Han}\p{Script=Hiragana}\p{Script=Katakana}]',
  unicode: true,
);
final RegExp _richTokenPattern = RegExp(
  r"([\p{L}\p{N}]+(?:['’][\p{L}\p{N}]+)*|\s+|[^\p{L}\p{N}\s]+)",
  unicode: true,
);
final RegExp craftIpaWhitespacePattern = RegExp(r'\s+');

/// Derivation memos keyed by the identity of the Azure word list.
final Expando<L1Store<Object, Object>> _azureWordsMemo = Expando(
  'craftAzureWordsMemo',
);
final List<AzureWordAssessment> _emptyAzureWords = [];

L1Store<Object, Object> craftIpaMemoBucket(
  List<AzureWordAssessment> azureWords,
) {
  final key = azureWords.isEmpty ? _emptyAzureWords : azureWords;
  return _azureWordsMemo[key] ??= L1Store<Object, Object>(capacity: 512);
}

final L1Store<Object, Object> craftSentenceMemoBucket = L1Store<Object, Object>(
  capacity: 512,
);

final class _MatchTokensKey {
  _MatchTokensKey(this.tokens) : hashCode = Object.hashAll(tokens);

  final List<String> tokens;

  @override
  final int hashCode;

  @override
  bool operator ==(Object other) =>
      other is _MatchTokensKey && listEquals(other.tokens, tokens);
}

/// Normalizes a word token across Unicode scripts by lowercasing and removing
/// non-letter, non-number punctuation.
String normalizeCraftWord(String word) =>
    word.toLowerCase().replaceAll(_stripNonWordPattern, '').trim();

typedef CraftSurfaceSpan = ({String text, int? azureWordIndex});

List<({int originalIndex, AzureWordAssessment word})> _referenceAzureWords(
  List<AzureWordAssessment> azureWords,
) => [
  for (var i = 0; i < azureWords.length; i++)
    if (azureWords[i].pronunciationAssessment.errorType != 'Insertion')
      (originalIndex: i, word: azureWords[i]),
];

/// Matches [surfaceTokens] sequentially against non-insertion [azureWords],
/// returning each token's original index in [azureWords] (`null` when a token
/// has no normalized word or no match in window).
List<int?> matchAzureAssessmentWordIndices(
  List<String> surfaceTokens,
  List<AzureWordAssessment> azureWords,
) {
  final bucket = craftIpaMemoBucket(azureWords);
  final key = _MatchTokensKey(surfaceTokens);
  final cached = bucket.peek(key);
  if (cached != null) return cached as List<int?>;
  final result = _matchAzureAssessmentWordIndices(surfaceTokens, azureWords);
  bucket.put(key, result);
  return result;
}

List<int?> _matchAzureAssessmentWordIndices(
  List<String> surfaceTokens,
  List<AzureWordAssessment> azureWords,
) {
  final out = List<int?>.filled(surfaceTokens.length, null);
  final refWords = _referenceAzureWords(azureWords);
  if (refWords.isEmpty || surfaceTokens.isEmpty) return out;
  var cursor = 0;
  for (var i = 0; i < surfaceTokens.length; i++) {
    final norm = normalizeCraftWord(surfaceTokens[i]);
    if (norm.isEmpty) continue;
    final limit = math.min(refWords.length - 1, cursor + 3);
    final matchedRefIdx = _findRefMatchIndex(
      norm: norm,
      refWords: refWords,
      start: cursor,
      limit: limit,
    );
    if (matchedRefIdx != null) {
      out[i] = refWords[matchedRefIdx].originalIndex;
      cursor = matchedRefIdx + 1;
      continue;
    }
    var acc = '';
    for (var j = cursor; j <= limit; j++) {
      final wNorm = normalizeCraftWord(refWords[j].word.word);
      if (wNorm.isEmpty) continue;
      acc += wNorm;
      if (acc == norm) {
        out[i] = _worstRefOriginalIndex(refWords, cursor, j);
        cursor = j + 1;
        break;
      }
      if (!norm.startsWith(acc)) break;
    }
  }
  return out;
}

/// Segments [text] verbatim into display spans paired with each span's original
/// non-insertion index in [azureWords], including sub-segmenting unsegmented
/// Chinese/Japanese surface runs along reference word boundaries.
List<CraftSurfaceSpan> segmentCraftSurfaceForAzure(
  String text,
  List<AzureWordAssessment> azureWords, {
  required bool forIpaWrap,
}) {
  final bucket = craftIpaMemoBucket(azureWords);
  final key = (forIpaWrap, text);
  final cached = bucket.peek(key);
  if (cached != null) return cached as List<CraftSurfaceSpan>;
  final result = _segmentCraftSurfaceForAzure(
    text,
    azureWords,
    forIpaWrap: forIpaWrap,
  );
  bucket.put(key, result);
  return result;
}

List<CraftSurfaceSpan> _segmentCraftSurfaceForAzure(
  String text,
  List<AzureWordAssessment> azureWords, {
  required bool forIpaWrap,
}) {
  final coarseTokens = forIpaWrap
      ? text
            .split(craftIpaWhitespacePattern)
            .where((t) => t.isNotEmpty)
            .toList()
      : _richTokenPattern.allMatches(text).map((m) => m.group(0)!).toList();
  if (coarseTokens.isEmpty) return const [];

  final refWords = _referenceAzureWords(azureWords);
  if (refWords.isEmpty) {
    return [for (final tok in coarseTokens) (text: tok, azureWordIndex: null)];
  }

  final spans = <CraftSurfaceSpan>[];
  var cursor = 0;
  for (final tok in coarseTokens) {
    final norm = normalizeCraftWord(tok);
    if (norm.isEmpty) {
      spans.add((text: tok, azureWordIndex: null));
      continue;
    }
    final limit = math.min(refWords.length - 1, cursor + 3);
    final directRefIdx = _findRefMatchIndex(
      norm: norm,
      refWords: refWords,
      start: cursor,
      limit: limit,
    );
    if (directRefIdx != null) {
      spans.add((
        text: tok,
        azureWordIndex: refWords[directRefIdx].originalIndex,
      ));
      cursor = directRefIdx + 1;
      continue;
    }
    if (_cjkOrKanaPattern.hasMatch(tok)) {
      final split = _segmentCjkToken(
        tok: tok,
        refWords: refWords,
        startCursor: cursor,
      );
      if (split != null) {
        spans.addAll(split.spans);
        cursor = split.nextCursor;
        continue;
      }
    }
    var acc = '';
    int? combinedOriginalIdx;
    for (var j = cursor; j <= limit; j++) {
      final wNorm = normalizeCraftWord(refWords[j].word.word);
      if (wNorm.isEmpty) continue;
      acc += wNorm;
      if (acc == norm) {
        combinedOriginalIdx = _worstRefOriginalIndex(refWords, cursor, j);
        cursor = j + 1;
        break;
      }
      if (!norm.startsWith(acc)) break;
    }
    spans.add((text: tok, azureWordIndex: combinedOriginalIdx));
  }
  return spans;
}

({List<CraftSurfaceSpan> spans, int nextCursor})? _segmentCjkToken({
  required String tok,
  required List<({int originalIndex, AzureWordAssessment word})> refWords,
  required int startCursor,
}) {
  final charEntries = <({int start, int end, String normChar})>[];
  var byteOffset = 0;
  for (final r in tok.runes) {
    final ch = String.fromCharCode(r);
    final nextOffset = byteOffset + ch.length;
    final normChar = normalizeCraftWord(ch);
    if (normChar.isNotEmpty) {
      for (final nr in normChar.runes) {
        charEntries.add((
          start: byteOffset,
          end: nextOffset,
          normChar: String.fromCharCode(nr),
        ));
      }
    }
    byteOffset = nextOffset;
  }
  if (charEntries.isEmpty) return null;

  final fullNorm = charEntries.map((e) => e.normChar).join();
  var normPos = 0;
  var sliceStart = 0;
  var cursor = startCursor;
  final result = <CraftSurfaceSpan>[];

  while (normPos < charEntries.length && cursor < refWords.length) {
    final limit = math.min(refWords.length - 1, cursor + 3);
    int? foundRefIdx;
    String foundNorm = '';
    for (var j = cursor; j <= limit; j++) {
      final cand = normalizeCraftWord(refWords[j].word.word);
      if (cand.isEmpty) continue;
      if (fullNorm.startsWith(cand, normPos)) {
        foundRefIdx = j;
        foundNorm = cand;
        break;
      }
    }
    if (foundRefIdx == null) break;

    final matchedEndNorm = normPos + foundNorm.length;
    final sliceEnd = matchedEndNorm >= charEntries.length
        ? tok.length
        : charEntries[matchedEndNorm - 1].end;
    result.add((
      text: tok.substring(sliceStart, sliceEnd),
      azureWordIndex: refWords[foundRefIdx].originalIndex,
    ));
    sliceStart = sliceEnd;
    normPos = matchedEndNorm;
    cursor = foundRefIdx + 1;
  }

  if (result.isEmpty) return null;
  if (sliceStart < tok.length) {
    result.add((text: tok.substring(sliceStart), azureWordIndex: null));
  }
  return (spans: result, nextCursor: cursor);
}

int? _findRefMatchIndex({
  required String norm,
  required List<({int originalIndex, AzureWordAssessment word})> refWords,
  required int start,
  required int limit,
}) {
  for (var j = start; j <= limit; j++) {
    if (normalizeCraftWord(refWords[j].word.word) == norm) return j;
  }
  return null;
}

int _worstRefOriginalIndex(
  List<({int originalIndex, AzureWordAssessment word})> refWords,
  int start,
  int end,
) {
  var worstOriginalIdx = refWords[start].originalIndex;
  var worstScore = refWords[start].word.pronunciationAssessment.accuracyScore;
  for (var k = start + 1; k <= end; k++) {
    final score = refWords[k].word.pronunciationAssessment.accuracyScore;
    if (score < worstScore) {
      worstScore = score;
      worstOriginalIdx = refWords[k].originalIndex;
    }
  }
  return worstOriginalIdx;
}
