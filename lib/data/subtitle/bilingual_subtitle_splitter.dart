/// Detects bilingual subtitle cues and splits them into separate target
/// (practice) and translation (overlay) tracks.
library;

import 'package:flutter/foundation.dart' show compute;

import 'ass_parser.dart';
import 'subtitle_markup_parser.dart';
import 'transcript_line.dart';

enum _ScriptKind { latin, han, japanese, hangul, arabic, cyrillic, other }

class BilingualCuePair {
  const BilingualCuePair({
    required this.startMs,
    required this.durationMs,
    required this.primary,
    required this.secondary,
  });

  final int startMs;
  final int durationMs;
  final String primary;
  final String secondary;
}

class BilingualSplitResult {
  const BilingualSplitResult({
    required this.isBilingual,
    required this.primaryLines,
    required this.secondaryLines,
    required this.bilingualCueCount,
    required this.candidateCueCount,
    this.detectedPrimaryLanguage,
    this.detectedSecondaryLanguage,
  });

  final bool isBilingual;
  final List<TranscriptLine> primaryLines;
  final List<TranscriptLine> secondaryLines;
  final int bilingualCueCount;
  final int candidateCueCount;
  final String? detectedPrimaryLanguage;
  final String? detectedSecondaryLanguage;

  double get bilingualCueRatio =>
      candidateCueCount == 0 ? 0 : bilingualCueCount / candidateCueCount;

  List<BilingualCuePair> samplePairs({int limit = 3}) {
    if (limit <= 0 || primaryLines.isEmpty || secondaryLines.isEmpty) {
      return const [];
    }
    final exactByWindow = <(int, int), List<int>>{};
    for (var j = 0; j < secondaryLines.length; j++) {
      final line = secondaryLines[j];
      if (line.text.trim().isEmpty) continue;
      exactByWindow
          .putIfAbsent((line.startMs, line.durationMs), () => [])
          .add(j);
    }
    final used = List<bool>.filled(secondaryLines.length, false);
    final pairs = <BilingualCuePair>[];
    for (final primary in primaryLines) {
      if (pairs.length >= limit) break;
      if (primary.text.trim().isEmpty) continue;
      int? matchIdx;
      final bucket = exactByWindow[(primary.startMs, primary.durationMs)];
      if (bucket != null) {
        while (bucket.isNotEmpty) {
          final candidateIdx = bucket.removeAt(0);
          if (!used[candidateIdx]) {
            matchIdx = candidateIdx;
            break;
          }
        }
      }
      if (matchIdx == null) {
        final primaryEnd = primary.startMs + primary.durationMs;
        for (var j = 0; j < secondaryLines.length; j++) {
          if (used[j]) continue;
          final secondary = secondaryLines[j];
          if (secondary.text.trim().isEmpty) continue;
          final startDelta = secondary.startMs - primary.startMs;
          if (startDelta > _kPairToleranceMs) break;
          if (startDelta.abs() <= _kPairToleranceMs &&
              ((secondary.startMs + secondary.durationMs) - primaryEnd).abs() <=
                  _kPairToleranceMs) {
            matchIdx = j;
            break;
          }
        }
      }
      if (matchIdx == null) continue;
      used[matchIdx] = true;
      pairs.add(
        BilingualCuePair(
          startMs: primary.startMs,
          durationMs: primary.durationMs,
          primary: primary.text,
          secondary: secondaryLines[matchIdx].text,
        ),
      );
    }
    return pairs;
  }

  BilingualSplitResult swapped() => BilingualSplitResult(
    isBilingual: isBilingual,
    primaryLines: secondaryLines,
    secondaryLines: primaryLines,
    bilingualCueCount: bilingualCueCount,
    candidateCueCount: candidateCueCount,
    detectedPrimaryLanguage: detectedSecondaryLanguage,
    detectedSecondaryLanguage: detectedPrimaryLanguage,
  );
}

const int _kMinBilingualCues = 2;
const double _kMinBilingualRatio = 0.4;
const int _kPairToleranceMs = 250;

/// Combined cue-text length above which the gated splits
/// ([splitBilingualLinesGated] / [splitBilingualAssEventsGated]) run off the
/// UI isolate, matching [kParseSubtitleComputeBytes] so every stage of one
/// large sidecar import crosses the same threshold together.
const int kSplitBilingualComputeChars = 16 * 1024;

typedef _LinesSplitArg = ({
  List<TranscriptLine> lines,
  String? learningLanguage,
  String? nativeLanguage,
});

typedef _AssSplitArg = ({
  List<AssDialogueEvent> events,
  String? learningLanguage,
  String? nativeLanguage,
});

int _charsOfLines(List<TranscriptLine> lines) {
  var total = 0;
  for (final line in lines) {
    total += line.text.length;
  }
  return total;
}

int _charsOfEvents(List<AssDialogueEvent> events) {
  var total = 0;
  for (final event in events) {
    total += event.text.length;
  }
  return total;
}

BilingualSplitResult _splitLinesArg(_LinesSplitArg arg) => splitBilingualLines(
  arg.lines,
  learningLanguage: arg.learningLanguage,
  nativeLanguage: arg.nativeLanguage,
);

BilingualSplitResult _splitAssArg(_AssSplitArg arg) => splitBilingualAssEvents(
  arg.events,
  learningLanguage: arg.learningLanguage,
  nativeLanguage: arg.nativeLanguage,
);

/// [splitBilingualLines] moved off the UI isolate once the combined cue text
/// exceeds [kSplitBilingualComputeChars].
Future<BilingualSplitResult> splitBilingualLinesGated(
  List<TranscriptLine> lines, {
  String? learningLanguage,
  String? nativeLanguage,
}) {
  if (_charsOfLines(lines) <= kSplitBilingualComputeChars) {
    return Future.value(
      splitBilingualLines(
        lines,
        learningLanguage: learningLanguage,
        nativeLanguage: nativeLanguage,
      ),
    );
  }
  return compute(_splitLinesArg, (
    lines: lines,
    learningLanguage: learningLanguage,
    nativeLanguage: nativeLanguage,
  ), debugLabel: 'bilingual-split-lines');
}

/// [splitBilingualAssEvents] moved off the UI isolate under the same
/// threshold as [splitBilingualLinesGated].
Future<BilingualSplitResult> splitBilingualAssEventsGated(
  List<AssDialogueEvent> events, {
  String? learningLanguage,
  String? nativeLanguage,
}) {
  if (_charsOfEvents(events) <= kSplitBilingualComputeChars) {
    return Future.value(
      splitBilingualAssEvents(
        events,
        learningLanguage: learningLanguage,
        nativeLanguage: nativeLanguage,
      ),
    );
  }
  return compute(_splitAssArg, (
    events: events,
    learningLanguage: learningLanguage,
    nativeLanguage: nativeLanguage,
  ), debugLabel: 'bilingual-split-ass');
}

/// Splits bilingual multi-line cues (`.srt`, `.vtt`, or single-dialogue `.ass`)
/// or overlapping same-window cue pairs into separate practice and translation
/// tracks.
BilingualSplitResult splitBilingualLines(
  List<TranscriptLine> lines, {
  String? learningLanguage,
  String? nativeLanguage,
}) {
  if (lines.isEmpty) {
    return const BilingualSplitResult(
      isBilingual: false,
      primaryLines: [],
      secondaryLines: [],
      bilingualCueCount: 0,
      candidateCueCount: 0,
    );
  }

  final multiLineResult = _splitMultiLineCues(
    lines,
    learningLanguage: learningLanguage,
    nativeLanguage: nativeLanguage,
  );
  if (multiLineResult.isBilingual) return multiLineResult;

  final pairedResult = _splitSameWindowPairs(
    lines,
    learningLanguage: learningLanguage,
    nativeLanguage: nativeLanguage,
  );
  if (pairedResult.isBilingual) return pairedResult;

  return multiLineResult;
}

/// Splits parsed `.ass`/`.ssa` dialogue events, checking both dual-style
/// simultaneous dialogue rows and `\N` multi-line rows.
BilingualSplitResult splitBilingualAssEvents(
  List<AssDialogueEvent> events, {
  String? learningLanguage,
  String? nativeLanguage,
}) {
  final lines = [for (final event in events) event.toTranscriptLine()];
  if (events.isEmpty) return splitBilingualLines(lines);

  final paired = _splitPairedAssEvents(
    events,
    learningLanguage: learningLanguage,
    nativeLanguage: nativeLanguage,
  );
  if (paired.isBilingual) return paired;

  return splitBilingualLines(
    lines,
    learningLanguage: learningLanguage,
    nativeLanguage: nativeLanguage,
  );
}

BilingualSplitResult _splitMultiLineCues(
  List<TranscriptLine> lines, {
  String? learningLanguage,
  String? nativeLanguage,
}) {
  final candidates =
      <
        ({
          TranscriptLine line,
          String top,
          String bottom,
          _ScriptKind topScript,
          _ScriptKind bottomScript,
        })
      >[];
  var contrasting = 0;

  for (final line in lines) {
    final split = _splitCueIntoTwoHalves(line.text);
    if (split == null) continue;
    final topScript = _dominantScript(split.top);
    final bottomScript = _dominantScript(split.bottom);
    candidates.add((
      line: line,
      top: split.top,
      bottom: split.bottom,
      topScript: topScript,
      bottomScript: bottomScript,
    ));
    if (_scriptsContrast(topScript, bottomScript)) {
      contrasting++;
    }
  }

  if (contrasting < _kMinBilingualCues ||
      candidates.isEmpty ||
      contrasting / candidates.length < _kMinBilingualRatio) {
    return BilingualSplitResult(
      isBilingual: false,
      primaryLines: lines,
      secondaryLines: const [],
      bilingualCueCount: contrasting,
      candidateCueCount: candidates.length,
    );
  }

  final topCounts = <_ScriptKind, int>{};
  final bottomCounts = <_ScriptKind, int>{};
  for (final c in candidates) {
    if (!_scriptsContrast(c.topScript, c.bottomScript)) continue;
    topCounts[c.topScript] = (topCounts[c.topScript] ?? 0) + 1;
    bottomCounts[c.bottomScript] = (bottomCounts[c.bottomScript] ?? 0) + 1;
  }

  final topScript = _mostCommonScript(topCounts);
  final bottomScript = _mostCommonScript(bottomCounts);
  final swap = _shouldSwapByHints(
    topScript: topScript,
    bottomScript: bottomScript,
    learningLanguage: learningLanguage,
    nativeLanguage: nativeLanguage,
  );

  final topPrimary = <TranscriptLine>[];
  final bottomSecondary = <TranscriptLine>[];
  for (final line in lines) {
    final split = _splitCueIntoTwoHalves(line.text);
    if (split == null) {
      topPrimary.add(line);
      continue;
    }
    final sTop = _dominantScript(split.top);
    final sBottom = _dominantScript(split.bottom);
    final shouldFlip =
        (swap && _scriptsContrast(sTop, sBottom)) ||
        (!swap &&
            topScript != null &&
            bottomScript != null &&
            sTop == bottomScript &&
            sBottom == topScript);
    final first = shouldFlip ? split.bottom : split.top;
    final second = shouldFlip ? split.top : split.bottom;
    topPrimary.add(
      TranscriptLine(
        text: first,
        startMs: line.startMs,
        durationMs: line.durationMs,
      ),
    );
    bottomSecondary.add(
      TranscriptLine(
        text: second,
        startMs: line.startMs,
        durationMs: line.durationMs,
      ),
    );
  }

  final resolvedPrimaryScript = swap ? bottomScript : topScript;
  final resolvedSecondaryScript = swap ? topScript : bottomScript;
  return BilingualSplitResult(
    isBilingual: true,
    primaryLines: topPrimary,
    secondaryLines: bottomSecondary,
    bilingualCueCount: contrasting,
    candidateCueCount: candidates.length,
    detectedPrimaryLanguage: _languageCodeForScript(resolvedPrimaryScript),
    detectedSecondaryLanguage: _languageCodeForScript(resolvedSecondaryScript),
  );
}

BilingualSplitResult _splitSameWindowPairs(
  List<TranscriptLine> lines, {
  String? learningLanguage,
  String? nativeLanguage,
}) {
  final syntheticEvents = [
    for (final line in lines)
      AssDialogueEvent(
        layer: 0,
        startMs: line.startMs,
        endMs: line.startMs + line.durationMs,
        style: '',
        name: '',
        text: line.text,
      ),
  ];
  return _splitPairedAssEvents(
    syntheticEvents,
    learningLanguage: learningLanguage,
    nativeLanguage: nativeLanguage,
  );
}

BilingualSplitResult _splitPairedAssEvents(
  List<AssDialogueEvent> events, {
  String? learningLanguage,
  String? nativeLanguage,
}) {
  final used = List<bool>.filled(events.length, false);
  final pairs =
      <
        ({
          AssDialogueEvent a,
          AssDialogueEvent b,
          _ScriptKind sa,
          _ScriptKind sb,
        })
      >[];
  var pairCount = 0;

  for (var i = 0; i < events.length; i++) {
    if (used[i]) continue;
    final current = events[i];
    int? partnerIdx;
    for (var j = i + 1; j < events.length; j++) {
      if (used[j]) continue;
      final candidate = events[j];
      if (candidate.startMs - current.startMs > _kPairToleranceMs) break;
      if ((candidate.endMs - current.endMs).abs() > _kPairToleranceMs) continue;
      if (candidate.text.trim() == current.text.trim()) continue;
      partnerIdx = j;
      break;
    }
    if (partnerIdx == null) continue;
    final partner = events[partnerIdx];
    final sa = _dominantScript(current.text);
    final sb = _dominantScript(partner.text);
    if (_scriptsContrast(sa, sb)) {
      used[i] = true;
      used[partnerIdx] = true;
      pairs.add((a: current, b: partner, sa: sa, sb: sb));
      pairCount++;
    }
  }

  final totalGroups = events.length - pairCount;
  if (pairCount < _kMinBilingualCues ||
      totalGroups <= 0 ||
      pairCount / totalGroups < _kMinBilingualRatio) {
    return BilingualSplitResult(
      isBilingual: false,
      primaryLines: [for (final event in events) event.toTranscriptLine()],
      secondaryLines: const [],
      bilingualCueCount: pairCount,
      candidateCueCount: totalGroups,
    );
  }

  final firstCounts = <_ScriptKind, int>{};
  final secondCounts = <_ScriptKind, int>{};
  for (final pair in pairs) {
    firstCounts[pair.sa] = (firstCounts[pair.sa] ?? 0) + 1;
    secondCounts[pair.sb] = (secondCounts[pair.sb] ?? 0) + 1;
  }
  final dominantA = _mostCommonScript(firstCounts);
  final dominantB = _mostCommonScript(secondCounts);
  final swap = _shouldSwapByHints(
    topScript: dominantA,
    bottomScript: dominantB,
    learningLanguage: learningLanguage,
    nativeLanguage: nativeLanguage,
  );
  final primaryScript = swap ? dominantB : dominantA;
  final secondaryScript = swap ? dominantA : dominantB;

  final primaryLines = <TranscriptLine>[];
  final secondaryLines = <TranscriptLine>[];
  for (final pair in pairs) {
    final aIsPrimary =
        pair.sa == primaryScript || (pair.sb != primaryScript && !swap);
    final primaryEvent = aIsPrimary ? pair.a : pair.b;
    final secondaryEvent = aIsPrimary ? pair.b : pair.a;
    primaryLines.add(primaryEvent.toTranscriptLine());
    secondaryLines.add(secondaryEvent.toTranscriptLine());
  }
  for (var i = 0; i < events.length; i++) {
    if (!used[i]) {
      primaryLines.add(events[i].toTranscriptLine());
    }
  }
  primaryLines.sort((a, b) => a.startMs.compareTo(b.startMs));
  secondaryLines.sort((a, b) => a.startMs.compareTo(b.startMs));

  return BilingualSplitResult(
    isBilingual: true,
    primaryLines: primaryLines,
    secondaryLines: secondaryLines,
    bilingualCueCount: pairCount,
    candidateCueCount: totalGroups,
    detectedPrimaryLanguage: _languageCodeForScript(primaryScript),
    detectedSecondaryLanguage: _languageCodeForScript(secondaryScript),
  );
}

({String top, String bottom})? _splitCueIntoTwoHalves(String text) {
  final rawLines = text
      .split('\n')
      .map((line) => line.trim())
      .where((line) => line.isNotEmpty)
      .toList();
  if (rawLines.length < 2) return null;
  if (rawLines.length == 2) {
    return (top: rawLines[0], bottom: rawLines[1]);
  }

  final scripts = [for (final line in rawLines) _dominantScript(line)];
  final firstScript = scripts.first;
  var splitAt = -1;
  for (var i = 1; i < scripts.length; i++) {
    if (_scriptsContrast(firstScript, scripts[i])) {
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

_ScriptKind _dominantScript(String raw) {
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

  if (kana > 0 && kana + han >= latin) return _ScriptKind.japanese;
  if (hangul > 0 && hangul >= latin && hangul >= han) return _ScriptKind.hangul;
  if (arabic > 0 && arabic >= latin && arabic >= han) return _ScriptKind.arabic;
  if (cyrillic > 0 && cyrillic >= latin && cyrillic >= han) {
    return _ScriptKind.cyrillic;
  }
  if (latin == 0 && han == 0) return _ScriptKind.other;
  if (han > 0 && latin == 0) return _ScriptKind.han;
  if (latin > 0 && han == 0) return _ScriptKind.latin;
  return latin >= han ? _ScriptKind.latin : _ScriptKind.han;
}

bool _scriptsContrast(_ScriptKind a, _ScriptKind b) {
  if (a == _ScriptKind.other || b == _ScriptKind.other) return false;
  return a != b;
}

_ScriptKind? _mostCommonScript(Map<_ScriptKind, int> counts) {
  _ScriptKind? best;
  var bestCount = 0;
  for (final entry in counts.entries) {
    if (entry.value > bestCount) {
      best = entry.key;
      bestCount = entry.value;
    }
  }
  return best;
}

_ScriptKind? _scriptForLanguageHint(String? language) {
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
    'sv' => _ScriptKind.latin,
    'zh' => _ScriptKind.han,
    'ja' => _ScriptKind.japanese,
    'ko' => _ScriptKind.hangul,
    'ar' => _ScriptKind.arabic,
    'ru' || 'uk' => _ScriptKind.cyrillic,
    _ => null,
  };
}

bool _shouldSwapByHints({
  required _ScriptKind? topScript,
  required _ScriptKind? bottomScript,
  required String? learningLanguage,
  required String? nativeLanguage,
}) {
  if (topScript == null || bottomScript == null) return false;
  final learningScript = _scriptForLanguageHint(learningLanguage);
  final nativeScript = _scriptForLanguageHint(nativeLanguage);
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

String? _languageCodeForScript(_ScriptKind? script) => switch (script) {
  _ScriptKind.latin => 'en',
  _ScriptKind.han => 'zh',
  _ScriptKind.japanese => 'ja',
  _ScriptKind.hangul => 'ko',
  _ScriptKind.arabic => 'ar',
  _ScriptKind.cyrillic => 'ru',
  _ScriptKind.other || null => null,
};
