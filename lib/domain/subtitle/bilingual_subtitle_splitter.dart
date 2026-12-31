/// Detects bilingual subtitle cues and splits them into separate target
/// (practice) and translation (overlay) tracks.
library;

import 'dart:isolate';

import 'package:enjoy_player/domain/subtitle/ass_parser.dart';
import 'package:enjoy_player/domain/subtitle/bilingual_script_heuristics.dart';
import 'package:enjoy_player/domain/subtitle/bilingual_split_result.dart';
import 'package:enjoy_player/domain/transcript_line.dart';

export 'package:enjoy_player/domain/subtitle/bilingual_split_result.dart'
    show BilingualCuePair, BilingualSplitResult;

const int _kMinBilingualCues = 2;
const double _kMinBilingualRatio = 0.4;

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
  return Isolate.run(
    () => _splitLinesArg((
      lines: lines,
      learningLanguage: learningLanguage,
      nativeLanguage: nativeLanguage,
    )),
    debugName: 'bilingual-split-lines',
  );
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
  return Isolate.run(
    () => _splitAssArg((
      events: events,
      learningLanguage: learningLanguage,
      nativeLanguage: nativeLanguage,
    )),
    debugName: 'bilingual-split-ass',
  );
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
          SubtitleScriptKind topScript,
          SubtitleScriptKind bottomScript,
        })
      >[];
  var contrasting = 0;

  for (final line in lines) {
    final split = splitCueIntoTwoHalves(line.text);
    if (split == null) continue;
    final topScript = dominantSubtitleScript(split.top);
    final bottomScript = dominantSubtitleScript(split.bottom);
    candidates.add((
      line: line,
      top: split.top,
      bottom: split.bottom,
      topScript: topScript,
      bottomScript: bottomScript,
    ));
    if (subtitleScriptsContrast(topScript, bottomScript)) {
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

  final topCounts = <SubtitleScriptKind, int>{};
  final bottomCounts = <SubtitleScriptKind, int>{};
  for (final c in candidates) {
    if (!subtitleScriptsContrast(c.topScript, c.bottomScript)) continue;
    topCounts[c.topScript] = (topCounts[c.topScript] ?? 0) + 1;
    bottomCounts[c.bottomScript] = (bottomCounts[c.bottomScript] ?? 0) + 1;
  }

  final topScript = mostCommonSubtitleScript(topCounts);
  final bottomScript = mostCommonSubtitleScript(bottomCounts);
  final swap = shouldSwapSubtitleScriptsByHints(
    topScript: topScript,
    bottomScript: bottomScript,
    learningLanguage: learningLanguage,
    nativeLanguage: nativeLanguage,
  );

  final topPrimary = <TranscriptLine>[];
  final bottomSecondary = <TranscriptLine>[];
  for (final line in lines) {
    final split = splitCueIntoTwoHalves(line.text);
    if (split == null) {
      topPrimary.add(line);
      continue;
    }
    final sTop = dominantSubtitleScript(split.top);
    final sBottom = dominantSubtitleScript(split.bottom);
    final shouldFlip =
        (swap && subtitleScriptsContrast(sTop, sBottom)) ||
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
    detectedPrimaryLanguage: languageCodeForSubtitleScript(
      resolvedPrimaryScript,
    ),
    detectedSecondaryLanguage: languageCodeForSubtitleScript(
      resolvedSecondaryScript,
    ),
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
          SubtitleScriptKind sa,
          SubtitleScriptKind sb,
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
      if (candidate.startMs - current.startMs > kBilingualPairToleranceMs) {
        break;
      }
      if ((candidate.endMs - current.endMs).abs() > kBilingualPairToleranceMs) {
        continue;
      }
      if (candidate.text.trim() == current.text.trim()) continue;
      partnerIdx = j;
      break;
    }
    if (partnerIdx == null) continue;
    final partner = events[partnerIdx];
    final sa = dominantSubtitleScript(current.text);
    final sb = dominantSubtitleScript(partner.text);
    if (subtitleScriptsContrast(sa, sb)) {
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

  final firstCounts = <SubtitleScriptKind, int>{};
  final secondCounts = <SubtitleScriptKind, int>{};
  for (final pair in pairs) {
    firstCounts[pair.sa] = (firstCounts[pair.sa] ?? 0) + 1;
    secondCounts[pair.sb] = (secondCounts[pair.sb] ?? 0) + 1;
  }
  final dominantA = mostCommonSubtitleScript(firstCounts);
  final dominantB = mostCommonSubtitleScript(secondCounts);
  final swap = shouldSwapSubtitleScriptsByHints(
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
    detectedPrimaryLanguage: languageCodeForSubtitleScript(primaryScript),
    detectedSecondaryLanguage: languageCodeForSubtitleScript(secondaryScript),
  );
}
