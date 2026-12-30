import 'dart:math';

import 'package:enjoy_player/data/subtitle/transcript_line.dart';
import 'package:enjoy_player/features/lookup/application/sentence_boundaries.dart';
import 'package:enjoy_player/features/lookup/application/vocabulary_context_builder.dart';
import 'package:enjoy_player/core/echo/echo_state.dart';
import 'package:enjoy_player/data/subtitle/transcript_cue_lookup.dart';
import 'package:enjoy_player/features/vocabulary/application/media_vocabulary_context_builder.dart';
import 'package:enjoy_player/features/vocabulary/domain/media_vocabulary_context.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_models.dart';
import 'package:flutter_test/flutter_test.dart';

TranscriptLine _line(String text, int i) =>
    TranscriptLine(text: text, startMs: i * 1000, durationMs: 1000);

List<TranscriptLine> _markedTranscript(int count, {bool punctuated = true}) {
  return [
    for (var i = 0; i < count; i++)
      _line(
        '<i>w${i}a</i> w${i}b w${i}c w${i}d${punctuated && i % 3 == 0 ? '.' : ''}',
        i,
      ),
  ];
}

class _Scenario {
  const _Scenario(
    this.name,
    this.lines,
    this.echo,
    this.tSec,
    this.seedLineIndex,
  );

  final String name;
  final List<TranscriptLine> lines;
  final EchoState echo;
  final double tSec;
  final int? seedLineIndex;
}

List<_Scenario> _scenarios() {
  final long = _markedTranscript(300);
  final unpunctuated = _markedTranscript(300, punctuated: false);
  final short = [
    _line('She said hello', 0),
    _line('to the whole room.', 1),
    _line('Then she left.', 2),
    _line('And waved goodbye.', 3),
  ];
  return [
    _Scenario('no-echo position seed', long, EchoState.inactive, 150.5, null),
    _Scenario('no-echo tapped seed', long, EchoState.inactive, 0.5, 150),
    _Scenario(
      'echo multi-sentence window',
      long,
      const EchoState(
        active: true,
        startLineIndex: 99,
        endLineIndex: 101,
        startTimeSeconds: 99,
        endTimeSeconds: 102,
      ),
      100.5,
      null,
    ),
    _Scenario(
      'echo single-sentence falls through',
      short,
      const EchoState(
        active: true,
        startLineIndex: 0,
        endLineIndex: 0,
        startTimeSeconds: 0,
        endTimeSeconds: 1,
      ),
      0.2,
      0,
    ),
    _Scenario(
      'echo tapped outside region',
      long,
      const EchoState(
        active: true,
        startLineIndex: 50,
        endLineIndex: 51,
        startTimeSeconds: 50,
        endTimeSeconds: 52,
      ),
      20.0,
      250,
    ),
    _Scenario(
      'no punctuation bounded window',
      unpunctuated,
      EchoState.inactive,
      150.5,
      null,
    ),
    _Scenario('first-line seed', long, EchoState.inactive, 0.5, 0),
    _Scenario('last-line seed', long, EchoState.inactive, 299.5, 299),
  ];
}

VocabularyContextSpan? _legacyResolveSpan({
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
    final echoText = _legacyJoinLines(
      lines,
      echo.startLineIndex,
      echo.endLineIndex,
    );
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
  final expandedLines = lines.sublist(expStart, expEnd + 1);
  if (expandedLines.isEmpty) return null;

  final expandedText = expandedLines.map((l) => plainCueText(l.text)).join(' ');
  if (expandedText.isEmpty) return null;

  final sentenceBoundaries = getSentenceBoundaries(
    expandedText,
    primaryLanguage,
  );

  if (sentenceBoundaries.isEmpty) {
    return _legacyFallbackSpan(lines, expStart, expEnd);
  }

  var charIndex = 0;
  final lineCharPositions = <({int start, int end, int lineIndex})>[];
  for (var i = 0; i < expandedLines.length; i++) {
    final line = expandedLines[i];
    final plain = plainCueText(line.text);
    final lineStart = charIndex;
    charIndex += plain.length;
    final lineEnd = charIndex;
    lineCharPositions.add((
      start: lineStart,
      end: lineEnd,
      lineIndex: expStart + i,
    ));
    if (i < expandedLines.length - 1) {
      charIndex += 1;
    }
  }

  final baseLineIndex = seedIdx - expStart;
  if (baseLineIndex < 0 || baseLineIndex >= lineCharPositions.length) {
    return _legacyFallbackSpan(lines, expStart, expEnd);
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
    return _legacyFallbackSpan(lines, expStart, expEnd);
  }

  final endExclusive = min(contextEndLineIndex + 1, lines.length);
  if (contextStartLineIndex < 0 || contextStartLineIndex >= endExclusive) {
    return _legacyFallbackSpan(lines, expStart, expEnd);
  }

  final text = _legacyJoinLines(
    lines,
    contextStartLineIndex,
    contextEndLineIndex,
  );
  if (text == null) {
    return _legacyFallbackSpan(lines, expStart, expEnd);
  }
  return (
    text: text,
    startLineIndex: contextStartLineIndex,
    endLineIndex: contextEndLineIndex,
  );
}

VocabularyContextSpan? _legacyFallbackSpan(
  List<TranscriptLine> lines,
  int start,
  int end,
) {
  final text = _legacyJoinLines(lines, start, end);
  if (text == null) return null;
  return (text: text, startLineIndex: start, endLineIndex: end);
}

String? _legacyJoinLines(List<TranscriptLine> lines, int start, int end) {
  if (start < 0 || end >= lines.length || start > end) return null;
  final buf = StringBuffer();
  for (var i = start; i <= end; i++) {
    if (i > start) buf.write(' ');
    buf.write(plainCueText(lines[i].text));
  }
  final s = buf.toString().trim();
  return s.isEmpty ? null : s;
}

final Random _fuzzRandom = Random(7);

List<_Scenario> _fuzzScenarios(int count) {
  final cases = <_Scenario>[];
  for (var i = 0; i < count; i++) {
    final lineCount = 1 + _fuzzRandom.nextInt(40);
    final punctuated = _fuzzRandom.nextBool();
    final allEmpty = _fuzzRandom.nextInt(20) == 0;
    final lines = <TranscriptLine>[];
    for (var j = 0; j < lineCount; j++) {
      final words = 1 + _fuzzRandom.nextInt(8);
      final buf = StringBuffer();
      for (var w = 0; w < words; w++) {
        if (_fuzzRandom.nextBool()) buf.write('<b>');
        buf.write('word$j$w');
        if (_fuzzRandom.nextBool()) buf.write('</b>');
        buf.write(' ');
      }
      if (punctuated && _fuzzRandom.nextBool()) {
        buf.write(['.', '?', '。'][_fuzzRandom.nextInt(3)]);
      }
      lines.add(_line(allEmpty ? '   ' : buf.toString(), j));
    }
    final echoActive = _fuzzRandom.nextBool();
    var echo = EchoState.inactive;
    if (echoActive && lineCount >= 2) {
      var s = _fuzzRandom.nextInt(lineCount);
      var e = _fuzzRandom.nextInt(lineCount);
      if (s > e) {
        final t = s;
        s = e;
        e = t;
      }
      echo = EchoState(
        active: true,
        startLineIndex: s,
        endLineIndex: e,
        startTimeSeconds: s.toDouble(),
        endTimeSeconds: (e + 1).toDouble(),
      );
    }
    final seed = switch (_fuzzRandom.nextInt(10)) {
      < 7 => _fuzzRandom.nextInt(lineCount),
      < 9 => null,
      _ => lineCount + 100,
    };
    final tSec = _fuzzRandom.nextDouble() * lineCount;
    cases.add(_Scenario('fuzz-$i', lines, echo, tSec, seed));
  }
  return cases;
}

int _spanSink(VocabularyContextSpan? span) {
  if (span == null) return -1;
  return span.text.length * 31 + span.startLineIndex * 7 + span.endLineIndex;
}

int _mediaSink(MediaVocabularyContext? media) {
  if (media == null) return 0;
  return media.text.length * 13 + media.locator.start;
}

int _resolvePass(
  List<_Scenario> cases,
  VocabularyContextSpan? Function(_Scenario) resolve,
) {
  var sink = 0;
  for (var rep = 0; rep < 40; rep++) {
    for (final c in cases) {
      sink += _spanSink(resolve(c));
    }
  }
  return sink;
}

int _openPairPassLegacy(List<_Scenario> cases) {
  VocabularyContextSpan? resolve(_Scenario c) => _legacyResolveSpan(
    lines: c.lines,
    echo: c.echo,
    currentTimeSeconds: c.tSec,
    primaryLanguage: 'en',
    seedLineIndex: c.seedLineIndex,
  );
  var sink = 0;
  for (var rep = 0; rep < 40; rep++) {
    for (final c in cases) {
      final ctx = resolve(c)?.text;
      final media = mediaVocabularyContextFromSpan(
        span: resolve(c),
        lines: c.lines,
        sourceType: VocabularySourceType.video,
        sourceId: 'm-1',
      );
      sink += (ctx?.length ?? 0) + _mediaSink(media);
    }
  }
  return sink;
}

int _openPairPassProd(List<_Scenario> cases) {
  var sink = 0;
  for (var rep = 0; rep < 40; rep++) {
    for (final c in cases) {
      final span = resolveVocabularyContextSpan(
        lines: c.lines,
        echo: c.echo,
        currentTimeSeconds: c.tSec,
        primaryLanguage: 'en',
        seedLineIndex: c.seedLineIndex,
      );
      final media = mediaVocabularyContextFromSpan(
        span: span,
        lines: c.lines,
        sourceType: VocabularySourceType.video,
        sourceId: 'm-1',
      );
      sink += (span?.text.length ?? 0) + _mediaSink(media);
    }
  }
  return sink;
}

void main() {
  final scenarios = _scenarios();
  final fuzz = _fuzzScenarios(150);

  test('differential: production resolver matches the legacy derivation', () {
    var sink = 0;
    for (final c in [...scenarios, ...fuzz]) {
      final legacy = _legacyResolveSpan(
        lines: c.lines,
        echo: c.echo,
        currentTimeSeconds: c.tSec,
        primaryLanguage: 'en',
        seedLineIndex: c.seedLineIndex,
      );
      final prod = resolveVocabularyContextSpan(
        lines: c.lines,
        echo: c.echo,
        currentTimeSeconds: c.tSec,
        primaryLanguage: 'en',
        seedLineIndex: c.seedLineIndex,
      );
      expect(prod, legacy, reason: 'scenario=${c.name}');
      sink += _spanSink(prod);
    }
    expect(sink, greaterThan(0));
  });

  test('differential: zh punctuation corpus matches the legacy derivation', () {
    final lines = [
      for (var j = 0; j < 30; j++)
        _line(j.isEven ? '句子$j 的内容。' : '句子$j 没有结束标点', j),
    ];
    for (var seed = 0; seed < 30; seed++) {
      final echo = EchoState(
        active: seed.isEven,
        startLineIndex: seed.clamp(0, 29),
        endLineIndex: (seed + 1).clamp(0, 29),
        startTimeSeconds: seed.toDouble(),
        endTimeSeconds: (seed + 2).toDouble(),
      );
      final legacy = _legacyResolveSpan(
        lines: lines,
        echo: echo,
        currentTimeSeconds: seed + 0.5,
        primaryLanguage: 'zh-CN',
      );
      final prod = resolveVocabularyContextSpan(
        lines: lines,
        echo: echo,
        currentTimeSeconds: seed + 0.5,
        primaryLanguage: 'zh-CN',
      );
      expect(prod, legacy, reason: 'seed=$seed');
    }
  });

  test('open-pair sink parity: single resolution equals double resolution', () {
    int pairLegacy(_Scenario c) {
      final ctx = _legacyResolveSpan(
        lines: c.lines,
        echo: c.echo,
        currentTimeSeconds: c.tSec,
        primaryLanguage: 'en',
        seedLineIndex: c.seedLineIndex,
      )?.text;
      final media = mediaVocabularyContextFromSpan(
        span: _legacyResolveSpan(
          lines: c.lines,
          echo: c.echo,
          currentTimeSeconds: c.tSec,
          primaryLanguage: 'en',
          seedLineIndex: c.seedLineIndex,
        ),
        lines: c.lines,
        sourceType: VocabularySourceType.video,
        sourceId: 'm-1',
      );
      return (ctx?.length ?? 0) + _mediaSink(media);
    }

    int pairProd(_Scenario c) {
      final span = resolveVocabularyContextSpan(
        lines: c.lines,
        echo: c.echo,
        currentTimeSeconds: c.tSec,
        primaryLanguage: 'en',
        seedLineIndex: c.seedLineIndex,
      );
      final media = mediaVocabularyContextFromSpan(
        span: span,
        lines: c.lines,
        sourceType: VocabularySourceType.video,
        sourceId: 'm-1',
      );
      return (span?.text.length ?? 0) + _mediaSink(media);
    }

    var legacySink = 0;
    var prodSink = 0;
    for (final c in [...scenarios, ...fuzz]) {
      legacySink += pairLegacy(c);
      prodSink += pairProd(c);
    }
    expect(prodSink, legacySink);
    expect(legacySink, greaterThan(0));
  });

  const int benchPasses = 200;

  test(
    'bench (local only): legacy resolver, $benchPasses passes over 8 scenarios',
    tags: 'perf',
    skip: true,
    () {
      int pass(List<_Scenario> cases) => _resolvePass(
        cases,
        (c) => _legacyResolveSpan(
          lines: c.lines,
          echo: c.echo,
          currentTimeSeconds: c.tSec,
          primaryLanguage: 'en',
          seedLineIndex: c.seedLineIndex,
        ),
      );

      var sink = 0;
      for (var warm = 0; warm < 100; warm++) {
        sink += pass(scenarios);
      }
      final sw = Stopwatch()..start();
      for (var i = 0; i < benchPasses; i++) {
        sink += pass(scenarios);
      }
      sw.stop();
      // ignore: avoid_print
      print(
        'legacy resolve: ${sw.elapsedMicroseconds / 1000.0} ms (sink $sink)',
      );
    },
  );

  test(
    'bench (local only): single-strip resolver, $benchPasses passes over 8 scenarios',
    tags: 'perf',
    skip: true,
    () {
      int pass(List<_Scenario> cases) => _resolvePass(
        cases,
        (c) => resolveVocabularyContextSpan(
          lines: c.lines,
          echo: c.echo,
          currentTimeSeconds: c.tSec,
          primaryLanguage: 'en',
          seedLineIndex: c.seedLineIndex,
        ),
      );

      var sink = 0;
      for (var warm = 0; warm < 100; warm++) {
        sink += pass(scenarios);
      }
      final sw = Stopwatch()..start();
      for (var i = 0; i < benchPasses; i++) {
        sink += pass(scenarios);
      }
      sw.stop();
      // ignore: avoid_print
      print(
        'single-strip resolve: ${sw.elapsedMicroseconds / 1000.0} ms (sink $sink)',
      );
    },
  );

  test(
    'bench (local only): legacy double-resolution open, $benchPasses passes',
    tags: 'perf',
    skip: true,
    () {
      var sink = 0;
      for (var warm = 0; warm < 100; warm++) {
        sink += _openPairPassLegacy(scenarios);
      }
      final sw = Stopwatch()..start();
      for (var i = 0; i < benchPasses; i++) {
        sink += _openPairPassLegacy(scenarios);
      }
      sw.stop();
      // ignore: avoid_print
      print(
        'legacy open pair: ${sw.elapsedMicroseconds / 1000.0} ms (sink $sink)',
      );
    },
  );

  test(
    'bench (local only): single-resolution open, $benchPasses passes',
    tags: 'perf',
    skip: true,
    () {
      var sink = 0;
      for (var warm = 0; warm < 100; warm++) {
        sink += _openPairPassProd(scenarios);
      }
      final sw = Stopwatch()..start();
      for (var i = 0; i < benchPasses; i++) {
        sink += _openPairPassProd(scenarios);
      }
      sw.stop();
      // ignore: avoid_print
      print(
        'single-resolution open: ${sw.elapsedMicroseconds / 1000.0} ms (sink $sink)',
      );
    },
  );
}
