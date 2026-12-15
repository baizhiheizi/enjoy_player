/// Derives aligned per-word IPA labels for a Craft entry from stored
/// forced-alignment phones or Azure pronunciation assessment phonemes,
/// always preserving the verbatim surface tokens of `entry.activeText`.
library;

import 'dart:convert';
import 'dart:math' as math;

import 'package:azure_speech/azure_speech.dart';

import 'package:enjoy_player/core/cache/lru_store.dart';
import 'package:enjoy_player/core/json/json_cast.dart';
import 'package:enjoy_player/core/utils/list_equality.dart';
import 'package:enjoy_player/data/subtitle/transcript_line.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_state.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_word_ipa_layer.dart';

final RegExp _stripNonWordPattern = RegExp(r'[^\p{L}\p{N}]', unicode: true);
final RegExp _cjkOrKanaPattern = RegExp(
  r'[\p{Script=Han}\p{Script=Hiragana}\p{Script=Katakana}]',
  unicode: true,
);
final RegExp _richTokenPattern = RegExp(
  r"([\p{L}\p{N}]+(?:['’][\p{L}\p{N}]+)*|\s+|[^\p{L}\p{N}\s]+)",
  unicode: true,
);
final RegExp _whitespacePattern = RegExp(r'\s+');

/// Derivation memos keyed by the identity of the Azure word list: card
/// builds re-derive on every feed rebuild, but a given entry's feedback
/// (and therefore its word list) is the identical instance across those
/// rebuilds, while a fresh list simply misses and re-derives.
final Expando<L1Store<Object, Object>> _azureWordsMemo = Expando(
  'craftAzureWordsMemo',
);
final List<AzureWordAssessment> _emptyAzureWords = [];
const Object _nullAlignedWordsSentinel = Object();

L1Store<Object, Object> _memoBucket(List<AzureWordAssessment> azureWords) {
  final key = azureWords.isEmpty ? _emptyAzureWords : azureWords;
  return _azureWordsMemo[key] ??= L1Store<Object, Object>(capacity: 512);
}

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
  final bucket = _memoBucket(azureWords);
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
  final bucket = _memoBucket(azureWords);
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
      ? text.split(_whitespacePattern).where((t) => t.isNotEmpty).toList()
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

/// Builds [TranscriptWord]s with [TranscriptPhone] labels for [entry], or
/// returns `null` when neither alignment nor assessment carries phones.
/// Display text is always sliced directly from `entry.activeText`.
List<TranscriptWord>? craftAlignedWordsForEntry(
  CraftEntryModel entry,
  CraftMiniEchoFeedback? feedback,
) {
  final azureWords = feedback?.detail?.primaryNBest?.words ?? const [];
  final bucket = _memoBucket(azureWords);
  final alignmentJson = entry.alignmentJson ?? '';
  final key = (entry.activeVariant, entry.activeText, alignmentJson);
  final cached = bucket.peek(key);
  if (cached != null) {
    return identical(cached, _nullAlignedWordsSentinel)
        ? null
        : cached as List<TranscriptWord>;
  }
  final result = _deriveCraftAlignedWords(entry, azureWords);
  bucket.put(key, result ?? _nullAlignedWordsSentinel);
  return result;
}

List<TranscriptWord>? _deriveCraftAlignedWords(
  CraftEntryModel entry,
  List<AzureWordAssessment> azureWords,
) {
  final alignmentItems =
      (entry.activeVariant == CraftVariant.natural &&
          entry.alignmentJson != null &&
          entry.alignmentJson!.isNotEmpty)
      ? _parseAlignmentItems(entry.alignmentJson!)
      : null;

  final coarseTokens = entry.activeText
      .split(_whitespacePattern)
      .where((t) => t.isNotEmpty)
      .toList(growable: false);
  if (coarseTokens.isEmpty) return null;

  final matchedAlignment = alignmentItems == null
      ? null
      : _matchAlignmentToSurface(coarseTokens, alignmentItems);

  if (matchedAlignment != null) {
    final azureIndices = matchAzureAssessmentWordIndices(
      coarseTokens,
      azureWords,
    );
    final words = <TranscriptWord>[
      for (var i = 0; i < coarseTokens.length; i++)
        _buildSurfaceTranscriptWord(
          surfaceToken: coarseTokens[i],
          tokenIndex: i,
          alignment: matchedAlignment[i],
          azureWord: azureIndices[i] != null
              ? azureWords[azureIndices[i]!]
              : null,
        ),
    ];
    return transcriptWordsHavePhones(words) ? words : null;
  }

  final spans = segmentCraftSurfaceForAzure(
    entry.activeText,
    azureWords,
    forIpaWrap: true,
  );
  if (spans.isEmpty) return null;
  final words = <TranscriptWord>[
    for (var i = 0; i < spans.length; i++)
      _buildSurfaceTranscriptWord(
        surfaceToken: spans[i].text,
        tokenIndex: i,
        alignment: null,
        azureWord: spans[i].azureWordIndex != null
            ? azureWords[spans[i].azureWordIndex!]
            : null,
      ),
  ];
  return transcriptWordsHavePhones(words) ? words : null;
}

TranscriptWord _buildSurfaceTranscriptWord({
  required String surfaceToken,
  required int tokenIndex,
  required _AlignmentItem? alignment,
  required AzureWordAssessment? azureWord,
}) {
  final phoneLabels =
      alignment?.phones ??
      (azureWord != null ? _phonemesFromAzureWord(azureWord) : null);
  return TranscriptWord(
    text: surfaceToken,
    startMs: alignment?.startMs,
    durationMs: alignment?.durationMs,
    phones: _phonesFromStrings(phoneLabels, tokenIndex),
  );
}

List<String>? _phonemesFromAzureWord(AzureWordAssessment word) {
  final phonemes = word.phonemes;
  if (phonemes == null || phonemes.isEmpty) return null;
  final labels = [
    for (final p in phonemes)
      if (p.phoneme.trim().isNotEmpty) p.phoneme.trim(),
  ];
  return labels.isEmpty ? null : labels;
}

final class _AlignmentItem {
  const _AlignmentItem({
    required this.normWord,
    this.startMs,
    this.durationMs,
    this.phones,
  });

  final String normWord;
  final int? startMs;
  final int? durationMs;
  final List<String>? phones;
}

List<_AlignmentItem>? _parseAlignmentItems(String raw) {
  try {
    final decoded = jsonDecode(raw);
    if (decoded is! List) return null;
    final items = <_AlignmentItem>[];
    for (final entry in decoded) {
      final item = castJsonObjectOrNull(entry);
      if (item == null) continue;
      final word = (item['word'] ?? '').toString().trim();
      final norm = normalizeCraftWord(word);
      if (norm.isEmpty) continue;
      final rawPhones = item['phones'];
      List<String>? phoneLabels;
      if (rawPhones is List) {
        final parsed = [
          for (final p in rawPhones)
            if (p != null && p.toString().trim().isNotEmpty)
              p.toString().trim(),
        ];
        if (parsed.isNotEmpty) phoneLabels = parsed;
      }
      final startMs = item['startMs'] is num
          ? (item['startMs'] as num).toInt()
          : null;
      final endMs = item['endMs'] is num
          ? (item['endMs'] as num).toInt()
          : null;
      final durationMs = (startMs != null && endMs != null && endMs >= startMs)
          ? endMs - startMs
          : null;
      items.add(
        _AlignmentItem(
          normWord: norm,
          startMs: startMs,
          durationMs: durationMs,
          phones: phoneLabels,
        ),
      );
    }
    return items.isEmpty ? null : items;
  } on FormatException {
    return null;
  }
}

List<_AlignmentItem?>? _matchAlignmentToSurface(
  List<String> tokens,
  List<_AlignmentItem> items,
) {
  final matched = List<_AlignmentItem?>.filled(tokens.length, null);
  var cursor = 0;
  for (var i = 0; i < tokens.length; i++) {
    final norm = normalizeCraftWord(tokens[i]);
    if (norm.isEmpty) continue;
    if (cursor >= items.length) return null;
    if (items[cursor].normWord == norm) {
      matched[i] = items[cursor];
      cursor++;
      continue;
    }
    var acc = '';
    var j = cursor;
    final combinedPhones = <String>[];
    var hasAnyPhones = false;
    final groupStartMs = items[cursor].startMs;
    int? groupEndMs;
    while (j < items.length) {
      acc += items[j].normWord;
      final p = items[j].phones;
      if (p != null && p.isNotEmpty) {
        combinedPhones.addAll(p);
        hasAnyPhones = true;
      }
      final s = items[j].startMs;
      final d = items[j].durationMs;
      if (s != null && d != null) {
        groupEndMs = s + d;
      }
      j++;
      if (acc == norm) {
        final durationMs = (groupStartMs != null && groupEndMs != null)
            ? math.max(0, groupEndMs - groupStartMs)
            : null;
        matched[i] = _AlignmentItem(
          normWord: norm,
          startMs: groupStartMs,
          durationMs: durationMs,
          phones: hasAnyPhones ? combinedPhones : null,
        );
        cursor = j;
        break;
      }
      if (!norm.startsWith(acc)) return null;
    }
    if (matched[i] == null) return null;
  }
  return cursor == items.length ? matched : null;
}

List<TranscriptPhone>? _phonesFromStrings(List<String>? labels, int wordIndex) {
  if (labels == null || labels.isEmpty) return null;
  return [
    for (final label in labels)
      TranscriptPhone(phone: label, text: label, wordIndex: wordIndex),
  ];
}
