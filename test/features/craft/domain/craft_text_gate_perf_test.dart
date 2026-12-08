import 'dart:math';

import 'package:enjoy_player/features/craft/domain/craft_job_state.dart';
import 'package:enjoy_player/features/craft/domain/craft_request.dart';
import 'package:flutter_test/flutter_test.dart';

bool legacyIsDirty(String raw, String rewritten) =>
    normalizeCraftText(raw) != normalizeCraftText(rewritten);

List<CraftJobState> dirtyStates(List<(String, String)> pairs) => [
  for (final (raw, rewritten) in pairs)
    CraftJobState(rawTranscript: raw, rewrittenFromTranscript: rewritten),
];

bool stateIsDirty(CraftJobState state) => state.isRawTranscriptDirty;

const List<String> fuzzAlphabet = [
  'a',
  'z',
  'A',
  'Z',
  '0',
  '9',
  '-',
  ' ',
  '\t',
  '\n',
  '\r',
  '\u000B',
  '\u000C',
  ' ',
  '\u0085',
  ' ',
  ' ',
  ' ',
  ' ',
  ' ',
  ' ',
  ' ',
  ' ',
  ' ',
  ' ',
  '　',
  '﻿',
  '',
  '中',
  '\u{1F600}',
  'é',
];

String fuzzString(Random random, {int? length}) {
  final n = length ?? random.nextInt(65);
  return [
    for (var i = 0; i < n; i++)
      fuzzAlphabet[random.nextInt(fuzzAlphabet.length)],
  ].join();
}

List<String> fuzzCorpus({required int count, int offset = 0}) {
  final random = Random(20261117 + offset);
  return [for (var i = 0; i < count; i++) fuzzString(random)];
}

void expectDirtyAgrees(String raw, String rewritten) {
  final state = CraftJobState(
    rawTranscript: raw,
    rewrittenFromTranscript: rewritten,
  );
  expect(
    state.isRawTranscriptDirty,
    legacyIsDirty(raw, rewritten),
    reason:
        'dirty: raw=${String.fromCharCodes(raw.codeUnits)} '
        'rewritten=${String.fromCharCodes(rewritten.codeUnits)}',
  );
}

void main() {
  group('differential: dirty getter equals the collapse+trim composition', () {
    test('fuzz corpus, dirty getter', () {
      final corpus = fuzzCorpus(count: 500);
      for (var i = 0; i < corpus.length; i++) {
        expectDirtyAgrees(corpus[i], corpus[(i * 7 + 3) % corpus.length]);
        expectDirtyAgrees(corpus[i], corpus[i]);
        expectDirtyAgrees(corpus[i], '${corpus[i]}  \t\n\u0085   ');
        expectDirtyAgrees('  ${corpus[i]} \n', corpus[i]);
      }
    });

    test('dirty getter pins', () {
      const clean = CraftJobState(
        rawTranscript: 'hello world',
        rewrittenFromTranscript: 'hello world',
      );
      expect(clean.isRawTranscriptDirty, isFalse);
      const whitespaceOnly = CraftJobState(
        rawTranscript: '  hello \t world \u0085\n',
        rewrittenFromTranscript: 'hello world',
      );
      expect(whitespaceOnly.isRawTranscriptDirty, isFalse);
      const sameLengthDifferent = CraftJobState(
        rawTranscript: 'aaaaab',
        rewrittenFromTranscript: 'aaaaba',
      );
      expect(sameLengthDifferent.isRawTranscriptDirty, isTrue);
      const lengthDifference = CraftJobState(
        rawTranscript: 'edited text now longer',
        rewrittenFromTranscript: 'short',
      );
      expect(lengthDifference.isRawTranscriptDirty, isTrue);
      const emptyPair = CraftJobState();
      expect(emptyPair.isRawTranscriptDirty, isFalse);
    });
  });

  List<(String, String)> editedPairs() {
    final corpus = fuzzCorpus(count: 50, offset: 900);
    return [
      for (var i = 0; i < 50; i++)
        (
          '${corpus[i]} ${'x' * (i % 9)}',
          '${corpus[i]} ${'y' * ((i + 1) % 7)}',
        ),
    ];
  }

  int runDirtyPass(
    List<CraftJobState> states,
    bool Function(CraftJobState) dirty,
  ) {
    var sink = 0;
    for (final state in states) {
      if (dirty(state)) sink++;
    }
    return sink;
  }

  const int benchPasses = 200;

  test(
    'bench (local only): legacy dirty getter, $benchPasses passes over 50 '
    'edited pairs',
    skip: true,
    () {
      final pairs = editedPairs();
      bool legacyArm(CraftJobState state) => legacyIsDirty(
        state.rawTranscript ?? '',
        state.rewrittenFromTranscript ?? '',
      );
      final states = dirtyStates(pairs);
      var sink = 0;
      for (var warm = 0; warm < 100; warm++) {
        sink += runDirtyPass(states, legacyArm);
      }
      final sw = Stopwatch()..start();
      for (var i = 0; i < benchPasses; i++) {
        sink += runDirtyPass(states, legacyArm);
      }
      sw.stop();
      // ignore: avoid_print
      print(
        'legacy dirty getter: ${sw.elapsedMicroseconds / 1000.0} ms (sink $sink)',
      );
    },
  );

  test(
    'bench (local only): scan dirty getter, $benchPasses passes over 50 '
    'edited pairs',
    skip: true,
    () {
      final pairs = editedPairs();
      final states = dirtyStates(pairs);
      var sink = 0;
      for (var warm = 0; warm < 100; warm++) {
        sink += runDirtyPass(states, stateIsDirty);
      }
      final sw = Stopwatch()..start();
      for (var i = 0; i < benchPasses; i++) {
        sink += runDirtyPass(states, stateIsDirty);
      }
      sw.stop();
      // ignore: avoid_print
      print(
        'scan dirty getter: ${sw.elapsedMicroseconds / 1000.0} ms (sink $sink)',
      );
    },
  );
}
