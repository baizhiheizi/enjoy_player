/// Derives aligned per-word IPA labels for a Craft entry from stored
/// forced-alignment phones or Azure pronunciation assessment phonemes,
/// always preserving the verbatim surface tokens of `entry.activeText`.
library;

import 'dart:convert';
import 'dart:math' as math;

import 'package:azure_speech/azure_speech.dart';

import 'package:enjoy_player/core/cache/lru_store.dart';
import 'package:enjoy_player/core/json/gated_json_decode.dart';
import 'package:enjoy_player/core/json/json_cast.dart';
import 'package:enjoy_player/domain/transcript_line.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_state.dart';
import 'package:enjoy_player/features/craft/application/craft_timeline_enricher.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_surface_segmentation.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_word_ipa_layer.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:forced_alignment/forced_alignment.dart';

export 'package:enjoy_player/features/craft/presentation/widgets/craft_surface_segmentation.dart'
    show
        CraftSurfaceSpan,
        matchAzureAssessmentWordIndices,
        normalizeCraftWord,
        segmentCraftSurfaceForAzure;

part 'craft_alignment_matcher.dart';

const Object _nullAlignedWordsSentinel = Object();

typedef CraftPhonemizeFn = Future<List<PhonemeWord>?> Function(
  String text,
  String language,
);

final L1Store<(String language, String text), Object> _phonemizeFallbackMemo =
    L1Store<(String language, String text), Object>(capacity: 256);

@visibleForTesting
void clearCraftPhonemizeCacheForTest() => _phonemizeFallbackMemo.clear();

/// Synchronously checks the phonemize fallback cache for `(language, text)`.
/// Returns `null` on cache miss or when phonemize produced no labels.
List<TranscriptWord>? peekCraftPhonemizedWords(String language, String text) {
  final cached = _phonemizeFallbackMemo.peek((language, text));
  if (cached == null || identical(cached, _nullAlignedWordsSentinel)) {
    return null;
  }
  return cached as List<TranscriptWord>;
}

/// Whether `(language, text)` already has a cached phonemize lookup result
/// (including negative results).
bool hasCraftPhonemizedWordsCacheEntry(String language, String text) =>
    _phonemizeFallbackMemo.peekNoTouch((language, text)) != null;

/// Derives per-word IPA labels for [text] via on-device eSpeak phonemization
/// when forced-alignment phones are absent (e.g. Concise / Formal variants).
Future<List<TranscriptWord>?> resolveCraftPhonemizedWords(
  String language,
  String text, {
  CraftPhonemizeFn? phonemize,
}) async {
  final trimmed = text.trim();
  if (trimmed.isEmpty) return null;
  final key = (language, text);
  final cached = _phonemizeFallbackMemo.peek(key);
  if (cached != null) {
    return identical(cached, _nullAlignedWordsSentinel)
        ? null
        : cached as List<TranscriptWord>;
  }
  final phonemeWords = await (phonemize ?? _defaultCraftPhonemize)(
    trimmed,
    language,
  );
  final derived = phonemeWords == null
      ? null
      : craftAlignedWordsFromPhonemize(text, phonemeWords);
  _phonemizeFallbackMemo.put(key, derived ?? _nullAlignedWordsSentinel);
  return derived;
}

Future<List<PhonemeWord>?> _defaultCraftPhonemize(
  String text,
  String language,
) async {
  final alignLang = alignmentLanguageForCraft(language);
  if (alignLang == null || !espeakFfiIsAvailable()) return null;
  final outcome = await phonemizeLines(texts: [text], language: alignLang);
  if (outcome case PhonemizeSuccess(:final lines) when lines.isNotEmpty) {
    final words = lines.first.words;
    return words.isEmpty ? null : words;
  }
  return null;
}

/// Maps [phonemeWords] onto verbatim surface tokens of [text], keeping
/// trailing/leading punctuation attached to its word.
List<TranscriptWord>? craftAlignedWordsFromPhonemize(
  String text,
  List<PhonemeWord> phonemeWords,
) {
  final coarseTokens = text
      .split(craftIpaWhitespacePattern)
      .where((t) => t.isNotEmpty)
      .toList(growable: false);
  if (coarseTokens.isEmpty || phonemeWords.isEmpty) return null;
  final items = <_AlignmentItem>[
    for (final pw in phonemeWords)
      if (normalizeCraftWord(pw.text) case final norm when norm.isNotEmpty)
        _AlignmentItem(
          normWord: norm,
          phones: pw.phones.isEmpty ? null : pw.phones,
        ),
  ];
  if (items.isEmpty) return null;
  final matched =
      _matchAlignmentToSurface(coarseTokens, items) ??
      _matchAlignmentLoose(coarseTokens, items);
  final words = <TranscriptWord>[
    for (var i = 0; i < coarseTokens.length; i++)
      _buildSurfaceTranscriptWord(
        surfaceToken: coarseTokens[i],
        tokenIndex: i,
        alignment: matched[i],
        azureWord: null,
      ),
  ];
  return transcriptWordsHavePhones(words) ? words : null;
}

/// Builds [TranscriptWord]s with [TranscriptPhone] labels for [entry], or
/// returns `null` when neither alignment nor assessment carries phones.
/// Display text is always sliced directly from `entry.activeText`.
List<TranscriptWord>? craftAlignedWordsForEntry(
  CraftEntryModel entry,
  CraftMiniEchoFeedback? feedback,
) {
  final azureWords = feedback?.detail?.primaryNBest?.words ?? const [];
  final bucket = craftIpaMemoBucket(azureWords);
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

/// Returns a memoized alignment result without decoding payloads larger than
/// [kGatedJsonDecodeChars] on the UI isolate.
List<TranscriptWord>? peekOrDeriveCraftAlignedWordsForEntry(
  CraftEntryModel entry,
  CraftMiniEchoFeedback? feedback,
) {
  final azureWords = feedback?.detail?.primaryNBest?.words ?? const [];
  final bucket = craftIpaMemoBucket(azureWords);
  final alignmentJson = entry.alignmentJson ?? '';
  final key = (entry.activeVariant, entry.activeText, alignmentJson);
  final cached = bucket.peek(key);
  if (cached != null) {
    return identical(cached, _nullAlignedWordsSentinel)
        ? null
        : cached as List<TranscriptWord>;
  }
  if (alignmentJson.length > kGatedJsonDecodeChars) {
    return null;
  }
  final result = _deriveCraftAlignedWords(entry, azureWords);
  bucket.put(key, result ?? _nullAlignedWordsSentinel);
  return result;
}

/// Async counterpart of [craftAlignedWordsForEntry] that decodes alignment
/// JSON payloads larger than [kGatedJsonDecodeChars] off the UI isolate and
/// caches the result in [craftIpaMemoBucket].
Future<List<TranscriptWord>?> craftAlignedWordsForEntryGated(
  CraftEntryModel entry,
  CraftMiniEchoFeedback? feedback,
) async {
  final azureWords = feedback?.detail?.primaryNBest?.words ?? const [];
  final bucket = craftIpaMemoBucket(azureWords);
  final alignmentJson = entry.alignmentJson ?? '';
  final key = (entry.activeVariant, entry.activeText, alignmentJson);
  final cached = bucket.peek(key);
  if (cached != null) {
    return identical(cached, _nullAlignedWordsSentinel)
        ? null
        : cached as List<TranscriptWord>;
  }
  final alignmentItems =
      (entry.activeVariant == CraftVariant.natural && alignmentJson.isNotEmpty)
      ? await _parseAlignmentItemsGated(alignmentJson)
      : null;
  final result = _deriveCraftAlignedWordsFromItems(
    entry,
    azureWords,
    alignmentItems,
  );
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
  return _deriveCraftAlignedWordsFromItems(entry, azureWords, alignmentItems);
}

List<TranscriptWord>? _deriveCraftAlignedWordsFromItems(
  CraftEntryModel entry,
  List<AzureWordAssessment> azureWords,
  List<_AlignmentItem>? alignmentItems,
) {
  final coarseTokens = entry.activeText
      .split(craftIpaWhitespacePattern)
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

List<TranscriptPhone>? _phonesFromStrings(List<String>? labels, int wordIndex) {
  if (labels == null || labels.isEmpty) return null;
  return [
    for (final label in labels)
      TranscriptPhone(phone: label, text: label, wordIndex: wordIndex),
  ];
}
