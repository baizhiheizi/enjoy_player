import 'dart:io';
import 'dart:math';

import 'package:enjoy_player/features/vocabulary/domain/vocabulary_normalize.dart';
import 'package:flutter_test/flutter_test.dart';

const int _kWarmupPasses = 500;
const int _kSamples = 100;
const int _kRounds = 3;
const int _kWordsPerPass = 502;

int _benchSink = 0;

String _legacyNormalizeWord(String word) => word
    .toLowerCase()
    .trim()
    .replaceAll(RegExp(r'[^\p{L}\p{N}\s]', unicode: true), '');

const List<String> _wordShapes = [
  'hello',
  'Hello',
  'HELLO',
  "hello's",
  'hello!',
  '(hello)',
  'hello...',
  'hello-world',
  '  padded  ',
  '123',
  'abc123def',
  '你好',
  'こんにちは',
  'héllo wörld',
  'naïve café',
  ' drastically-longer-vocabulary-entry-with-many-segments ',
  '!!!',
  '   ',
  '',
  'mirëmëngjes',
  'добрый день',
  '日本語のテキスト',
  'emoji 😀 tail',
  'tab\tseparated',
];

String _wordAt(int index) {
  final shape = _wordShapes[index % _wordShapes.length];
  if (index % 7 == 0) return '$shape $index';
  return shape;
}

void main() {
  group('normalizeWord hoisted regex equivalence', () {
    test('curated edges match the per-call regex legacy', () {
      const edges = [
        '',
        ' ',
        'HELLO',
        "hello's",
        'hello, world!',
        '你好，世界！',
        '１２３',
        'ábc',
        '\u{1F600} emoji',
        'a\u{0301} combining',
        '-­-soft-hyphen-',
        'x​y',
      ];
      for (final word in edges) {
        expect(normalizeWord(word), _legacyNormalizeWord(word), reason: word);
      }
    });

    test('seeded fuzz matches the per-call regex legacy', () {
      final random = Random(20261204);
      const pieces = [
        'a',
        'Z',
        '9',
        ' ',
        '!',
        "'",
        '-',
        '，',
        '。',
        'é',
        '中',
        'タ',
        '\t',
        '\n',
        '\u{1F600}',
        '­',
        '​',
      ];
      for (var caseIndex = 0; caseIndex < 500; caseIndex++) {
        final length = random.nextInt(18);
        final buffer = StringBuffer();
        for (var i = 0; i < length; i++) {
          buffer.write(pieces[random.nextInt(pieces.length)]);
        }
        final word = buffer.toString();
        expect(
          normalizeWord(word),
          _legacyNormalizeWord(word),
          reason: 'case $caseIndex: ${word.runes.toList()}',
        );
      }
    });
  });

  test(
    'normalizeWord A/B (local only)',
    () {
      final mode = Platform.environment['NORMALIZE_BENCH_MODE'] ?? 'hoisted';
      final pass = mode == 'legacy'
          ? () {
              var sink = 0;
              for (var i = 0; i < _kWordsPerPass; i++) {
                final normalized = _legacyNormalizeWord(_wordAt(i));
                sink +=
                    normalized.length +
                    (normalized.isEmpty ? 0 : normalized.codeUnitAt(0));
              }
              _benchSink = sink;
            }
          : () {
              var sink = 0;
              for (var i = 0; i < _kWordsPerPass; i++) {
                final normalized = normalizeWord(_wordAt(i));
                sink +=
                    normalized.length +
                    (normalized.isEmpty ? 0 : normalized.codeUnitAt(0));
              }
              _benchSink = sink;
            };

      final medians = <double>[];
      for (var round = 0; round < _kRounds; round++) {
        for (var i = 0; i < _kWarmupPasses; i++) {
          pass();
        }
        final samples = <double>[];
        for (var i = 0; i < _kSamples; i++) {
          final sw = Stopwatch()..start();
          pass();
          sw.stop();
          samples.add(sw.elapsedMicroseconds / 1000);
        }
        samples.sort();
        medians.add(samples[samples.length ~/ 2]);
      }

      // ignore: avoid_print
      print(
        'normalizeWord bench ($mode): '
        '${medians.map((m) => m.toStringAsFixed(3)).join("/")} ms/pass '
        'sink=$_benchSink',
      );
      expect(medians, isNotEmpty);
    },
    tags: 'perf',
    skip: 'Local-only microbenchmark; run with --run-skipped.',
  );
}
