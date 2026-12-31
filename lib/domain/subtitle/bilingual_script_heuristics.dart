/// Unicode script and language-hint heuristics for bilingual subtitle splitting.
library;

import 'package:enjoy_player/domain/subtitle/subtitle_markup_parser.dart';

enum SubtitleScriptKind {
  latin,
  han,
  japanese,
  hangul,
  arabic,
  cyrillic,
  other,
}

({String top, String bottom})? splitCueIntoTwoHalves(String text) {
  final rawLines = text
      .split('\n')
      .map((line) => line.trim())
      .where((line) => line.isNotEmpty)
      .toList();
  if (rawLines.length < 2) return null;
  if (rawLines.length == 2) {
    return (top: rawLines[0], bottom: rawLines[1]);
  }

  final scripts = [for (final line in rawLines) dominantSubtitleScript(line)];
  final firstScript = scripts.first;
  var splitAt = -1;
  for (var i = 1; i < scripts.length; i++) {
    if (subtitleScriptsContrast(firstScript, scripts[i])) {
      splitAt = i;
      break;
    }
  }
  if (splitAt > 0) {
    return (
      top: rawLines.sublist(0, splitAt).join('\n'),
      bottom: rawLines.sublist(splitAt).join('\n'),
    );
  }
  return (top: rawLines.first, bottom: rawLines.sublist(1).join('\n'));
}

SubtitleScriptKind dominantSubtitleScript(String raw) {
  final plain = plainTextFromSubtitleMarkup(raw);
  var latin = 0;
  var han = 0;
  var kana = 0;
  var hangul = 0;
  var arabic = 0;
  var cyrillic = 0;

  for (final rune in plain.runes) {
    if ((rune >= 0x41 && rune <= 0x5A) ||
        (rune >= 0x61 && rune <= 0x7A) ||
        (rune >= 0x00C0 && rune <= 0x024F)) {
      latin++;
    } else if ((rune >= 0x3040 && rune <= 0x30FF) ||
        (rune >= 0x31F0 && rune <= 0x31FF)) {
      kana++;
    } else if ((rune >= 0xAC00 && rune <= 0xD7AF) ||
        (rune >= 0x1100 && rune <= 0x11FF) ||
        (rune >= 0x3130 && rune <= 0x318F)) {
      hangul++;
    } else if ((rune >= 0x4E00 && rune <= 0x9FFF) ||
        (rune >= 0x3400 && rune <= 0x4DBF) ||
        (rune >= 0x20000 && rune <= 0x2A6DF)) {
      han++;
    } else if ((rune >= 0x0600 && rune <= 0x06FF) ||
        (rune >= 0x0750 && rune <= 0x077F)) {
      arabic++;
    } else if (rune >= 0x0400 && rune <= 0x04FF) {
      cyrillic++;
    }
  }

  if (kana > 0 && kana + han >= latin) return SubtitleScriptKind.japanese;
  if (hangul > 0 && hangul >= latin && hangul >= han) {
    return SubtitleScriptKind.hangul;
  }
  if (arabic > 0 && arabic >= latin && arabic >= han) {
    return SubtitleScriptKind.arabic;
  }
  if (cyrillic > 0 && cyrillic >= latin && cyrillic >= han) {
    return SubtitleScriptKind.cyrillic;
  }
  if (latin == 0 && han == 0) return SubtitleScriptKind.other;
  if (han > 0 && latin == 0) return SubtitleScriptKind.han;
  if (latin > 0 && han == 0) return SubtitleScriptKind.latin;
  return latin >= han ? SubtitleScriptKind.latin : SubtitleScriptKind.han;
}

bool subtitleScriptsContrast(SubtitleScriptKind a, SubtitleScriptKind b) {
  if (a == SubtitleScriptKind.other || b == SubtitleScriptKind.other) {
    return false;
  }
  return a != b;
}

SubtitleScriptKind? mostCommonSubtitleScript(
  Map<SubtitleScriptKind, int> counts,
) {
  SubtitleScriptKind? best;
  var bestCount = 0;
  for (final entry in counts.entries) {
    if (entry.value > bestCount) {
      best = entry.key;
      bestCount = entry.value;
    }
  }
  return best;
}

SubtitleScriptKind? subtitleScriptForLanguageHint(String? language) {
  if (language == null) return null;
  final base = language.trim().toLowerCase().split(RegExp(r'[-_]')).first;
  return switch (base) {
    'en' ||
    'fr' ||
    'es' ||
    'de' ||
    'it' ||
    'pt' ||
    'nl' ||
    'sv' => SubtitleScriptKind.latin,
    'zh' => SubtitleScriptKind.han,
    'ja' => SubtitleScriptKind.japanese,
    'ko' => SubtitleScriptKind.hangul,
    'ar' => SubtitleScriptKind.arabic,
    'ru' || 'uk' => SubtitleScriptKind.cyrillic,
    _ => null,
  };
}

bool shouldSwapSubtitleScriptsByHints({
  required SubtitleScriptKind? topScript,
  required SubtitleScriptKind? bottomScript,
  required String? learningLanguage,
  required String? nativeLanguage,
}) {
  if (topScript == null || bottomScript == null) return false;
  final learningScript = subtitleScriptForLanguageHint(learningLanguage);
  final nativeScript = subtitleScriptForLanguageHint(nativeLanguage);
  if (learningScript != null) {
    if (topScript == learningScript && bottomScript != learningScript) {
      return false;
    }
    if (bottomScript == learningScript && topScript != learningScript) {
      return true;
    }
  }
  if (nativeScript != null) {
    if (topScript == nativeScript && bottomScript != nativeScript) {
      return true;
    }
    if (bottomScript == nativeScript && topScript != nativeScript) {
      return false;
    }
  }
  return false;
}

String? languageCodeForSubtitleScript(SubtitleScriptKind? script) =>
    switch (script) {
      SubtitleScriptKind.latin => 'en',
      SubtitleScriptKind.han => 'zh',
      SubtitleScriptKind.japanese => 'ja',
      SubtitleScriptKind.hangul => 'ko',
      SubtitleScriptKind.arabic => 'ar',
      SubtitleScriptKind.cyrillic => 'ru',
      SubtitleScriptKind.other || null => null,
    };
