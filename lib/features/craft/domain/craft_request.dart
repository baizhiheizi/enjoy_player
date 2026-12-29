/// Craft request normalization, script-aware min gate, and long-text threshold.
library;

import 'package:enjoy_player/core/utils/text_normalization.dart';

String normalizeCraftText(String input) => collapseWhitespace(input);

const int craftMinCjkChars = 2;

const int craftMinNonCjkChars = 4;

const int craftShortMaxChars = 250;

const int craftShortMaxSentences = 3;

const int craftMaxLongPassageChars = 10000;

const int craftMaxContextNoteChars = 200;

const int craftMaxTextLength = craftMaxLongPassageChars;

final RegExp _sentenceTerminatorPattern = RegExp(r'[.!?。！？]+');

bool meetsCraftMinTextLength(String input) {
  final normalized = normalizeCraftText(input);
  if (normalized.isEmpty) return false;
  var cjkCount = 0;
  var nonSpaceCount = 0;
  for (final rune in normalized.runes) {
    if (_isWhitespaceRune(rune)) continue;
    nonSpaceCount++;
    if (_isCjkOrKanaOrHangul(rune)) {
      cjkCount++;
      if (cjkCount >= craftMinCjkChars) return true;
    }
  }
  return nonSpaceCount >= craftMinNonCjkChars;
}

bool isCraftLongText(String input) {
  final normalized = normalizeCraftText(input);
  if (normalized.isEmpty) return false;
  if (normalized.length > craftShortMaxChars) return true;
  final sentences = normalized
      .split(_sentenceTerminatorPattern)
      .where((s) => s.trim().isNotEmpty)
      .length;
  return sentences > craftShortMaxSentences;
}

bool _isCjkOrKanaOrHangul(int rune) =>
    (rune >= 0x4E00 && rune <= 0x9FFF) ||
    (rune >= 0x3400 && rune <= 0x4DBF) ||
    (rune >= 0xF900 && rune <= 0xFAFF) ||
    (rune >= 0x3040 && rune <= 0x309F) ||
    (rune >= 0x30A0 && rune <= 0x30FF) ||
    (rune >= 0xAC00 && rune <= 0xD7AF);

bool _isWhitespaceRune(int rune) =>
    rune == 0x20 ||
    rune == 0x09 ||
    rune == 0x0A ||
    rune == 0x0D ||
    rune == 0x3000 ||
    rune == 0x00A0;
