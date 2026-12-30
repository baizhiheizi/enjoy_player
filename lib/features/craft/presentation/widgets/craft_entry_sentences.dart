/// Splits a Craft entry's active text into sentences and maps each sentence
/// to its start timestamp from `alignmentJson` when at least two sentences
/// align reliably.
library;

import 'dart:convert';

import 'package:enjoy_player/core/json/gated_json_decode.dart';
import 'package:enjoy_player/core/json/json_cast.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/domain/craft_sentence_splitter.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_surface_segmentation.dart';

final RegExp _wordTokenPattern = RegExp(
  r"[\p{L}\p{N}]+(?:['’][\p{L}\p{N}]+)*",
  unicode: true,
);

/// A sentence slice of a Craft entry's displayed text with its aligned start offset.
final class CraftAlignedSentence {
  const CraftAlignedSentence({
    required this.start,
    required this.end,
    required this.text,
    required this.startOffset,
  });

  final int start;
  final int end;
  final String text;
  final Duration startOffset;
}

final class _RawSentenceSlice {
  const _RawSentenceSlice({
    required this.start,
    required this.end,
    required this.text,
    required this.wordNorms,
  });

  final int start;
  final int end;
  final String text;
  final List<String> wordNorms;
}

final class _AlignedWordStart {
  const _AlignedWordStart({required this.normWord, required this.startMs});

  final String normWord;
  final int startMs;
}

/// Returns sentence slices mapped to start offsets from [entry]'s alignment
/// data when [text] (defaulting to `entry.activeText`) contains at least two
/// sentences and the alignment matches the displayed word sequence.
List<CraftAlignedSentence> craftAlignedSentencesForEntry(
  CraftEntryModel entry, {
  String? text,
}) {
  final rawAlignment = entry.alignmentJson;
  if (rawAlignment == null || rawAlignment.isEmpty) return const [];
  final displayText = text ?? entry.activeText;
  if (displayText.trim().isEmpty) return const [];

  final key = (entry.activeVariant, displayText, rawAlignment);
  final cached = craftSentenceMemoBucket.peek(key);
  if (cached != null) return cached as List<CraftAlignedSentence>;

  final result = _deriveCraftAlignedSentences(
    displayText,
    _parseAlignedWordStarts(rawAlignment),
  );
  final stored = result.isEmpty
      ? const <CraftAlignedSentence>[]
      : List<CraftAlignedSentence>.unmodifiable(result);
  craftSentenceMemoBucket.put(key, stored);
  return stored;
}

/// Returns memoized aligned sentences without decoding payloads larger than
/// [kGatedJsonDecodeChars] on the UI isolate.
List<CraftAlignedSentence> peekOrDeriveCraftAlignedSentencesForEntry(
  CraftEntryModel entry, {
  String? text,
}) {
  final rawAlignment = entry.alignmentJson;
  if (rawAlignment == null || rawAlignment.isEmpty) return const [];
  final displayText = text ?? entry.activeText;
  if (displayText.trim().isEmpty) return const [];

  final key = (entry.activeVariant, displayText, rawAlignment);
  final cached = craftSentenceMemoBucket.peek(key);
  if (cached != null) return cached as List<CraftAlignedSentence>;
  if (rawAlignment.length > kGatedJsonDecodeChars) return const [];

  final result = _deriveCraftAlignedSentences(
    displayText,
    _parseAlignedWordStarts(rawAlignment),
  );
  final stored = result.isEmpty
      ? const <CraftAlignedSentence>[]
      : List<CraftAlignedSentence>.unmodifiable(result);
  craftSentenceMemoBucket.put(key, stored);
  return stored;
}

/// Async counterpart of [craftAlignedSentencesForEntry] that decodes payloads
/// larger than [kGatedJsonDecodeChars] off the UI isolate and caches them in
/// [craftSentenceMemoBucket].
Future<List<CraftAlignedSentence>> craftAlignedSentencesForEntryGated(
  CraftEntryModel entry, {
  String? text,
}) async {
  final rawAlignment = entry.alignmentJson;
  if (rawAlignment == null || rawAlignment.isEmpty) return const [];
  final displayText = text ?? entry.activeText;
  if (displayText.trim().isEmpty) return const [];

  final key = (entry.activeVariant, displayText, rawAlignment);
  final cached = craftSentenceMemoBucket.peek(key);
  if (cached != null) return cached as List<CraftAlignedSentence>;

  final items = await _parseAlignedWordStartsGated(rawAlignment);
  final result = _deriveCraftAlignedSentences(displayText, items);
  final stored = result.isEmpty
      ? const <CraftAlignedSentence>[]
      : List<CraftAlignedSentence>.unmodifiable(result);
  craftSentenceMemoBucket.put(key, stored);
  return stored;
}

List<CraftAlignedSentence> _deriveCraftAlignedSentences(
  String displayText,
  List<_AlignedWordStart>? items,
) {
  final sentences = _splitSentenceSlices(displayText);
  if (sentences.length < 2) return const [];

  if (items == null || items.isEmpty) return const [];

  final result = <CraftAlignedSentence>[];
  var cursor = 0;
  var lastStartMs = 0;
  for (final sentence in sentences) {
    if (sentence.wordNorms.isEmpty) return const [];
    int? sentenceStartMs;
    for (final wordNorm in sentence.wordNorms) {
      if (cursor >= items.length) return const [];
      if (items[cursor].normWord == wordNorm) {
        sentenceStartMs ??= items[cursor].startMs;
        cursor++;
        continue;
      }
      var acc = '';
      var j = cursor;
      int? groupStartMs;
      var matched = false;
      while (j < items.length) {
        groupStartMs ??= items[j].startMs;
        acc += items[j].normWord;
        j++;
        if (acc == wordNorm) {
          sentenceStartMs ??= groupStartMs;
          cursor = j;
          matched = true;
          break;
        }
        if (!wordNorm.startsWith(acc)) return const [];
      }
      if (!matched) return const [];
    }
    if (sentenceStartMs == null || sentenceStartMs < lastStartMs) {
      return const [];
    }
    lastStartMs = sentenceStartMs;
    result.add(
      CraftAlignedSentence(
        start: sentence.start,
        end: sentence.end,
        text: sentence.text,
        startOffset: Duration(milliseconds: sentenceStartMs),
      ),
    );
  }
  if (cursor != items.length || result.length < 2) return const [];
  return result;
}

List<_RawSentenceSlice> _splitSentenceSlices(String text) {
  final slices = <_RawSentenceSlice>[];
  for (final slice in splitCraftSentenceSlices(text)) {
    final wordNorms = [
      for (final wordMatch in _wordTokenPattern.allMatches(slice.text))
        if (normalizeCraftWord(wordMatch.group(0)!) case final norm
            when norm.isNotEmpty)
          norm,
    ];
    if (wordNorms.isEmpty) continue;
    slices.add(
      _RawSentenceSlice(
        start: slice.start,
        end: slice.end,
        text: slice.text,
        wordNorms: wordNorms,
      ),
    );
  }
  return slices;
}

List<_AlignedWordStart>? _parseAlignedWordStarts(String raw) {
  try {
    final decoded = jsonDecode(raw);
    if (decoded is! List) return null;
    final items = <_AlignedWordStart>[];
    for (final entry in decoded) {
      final item = castJsonObjectOrNull(entry);
      if (item == null) continue;
      final word = (item['word'] ?? '').toString().trim();
      final norm = normalizeCraftWord(word);
      if (norm.isEmpty) continue;
      final startRaw = item['startMs'];
      if (startRaw is! num || startRaw < 0) return null;
      items.add(_AlignedWordStart(normWord: norm, startMs: startRaw.toInt()));
    }
    return items.isEmpty ? null : items;
  } on FormatException {
    return null;
  }
}

Future<List<_AlignedWordStart>?> _parseAlignedWordStartsGated(
  String raw,
) async {
  try {
    return await decodeJsonGated(raw, decode: _parseAlignedWordStarts)
        as List<_AlignedWordStart>?;
  } on FormatException {
    return null;
  }
}
