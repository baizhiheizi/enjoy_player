import 'package:enjoy_player/features/dictation/domain/dictation_diff.dart';
import 'package:enjoy_player/features/dictation/domain/dictation_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('word scan agrees with whitespace splitting and normalization', () {
    final text = List.generate(
      65536,
      (i) => 'a${String.fromCharCode(i)}b ${String.fromCharCode(i)}',
    ).join(' ');
    final expected = text
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => dictationWordOf(word).isNotEmpty)
        .toList();
    expect(countDictationWords(text), expected.length);
    expect(tokenizeDictationWords(text), expected);
  });

  group('dictationWordOf', () {
    test('normalizes casing and strips apostrophes and punctuation', () {
      expect(dictationWordOf("It's"), 'its');
      expect(dictationWordOf('don’t'), 'dont');
      expect(dictationWordOf('Hello,'), 'hello');
      expect(dictationWordOf('world!'), 'world');
      expect(dictationWordOf('semi;colon:'), 'semicolon');
      expect(dictationWordOf('[brackets]'), 'brackets');
      expect(dictationWordOf('dash-dash—em'), 'dashdashem');
    });
  });

  group('tokenizeDictationWords', () {
    test('splits whitespace and skips empty entries', () {
      expect(tokenizeDictationWords('  Hello   world \t from \n dart  '), [
        'Hello',
        'world',
        'from',
        'dart',
      ]);
    });
  });

  group('computeDictationDiff', () {
    test(
      'long near-match keeps insertion, substitution and original spelling',
      () {
        final words = List.generate(10000, (i) => 'Word$i!');
        final answer = words.map((word) => word.toLowerCase()).toList()
          ..last = 'other'
          ..insert(9998, 'new');
        final result = computeDictationDiff(words.join(' '), answer.join(' '));
        expect(result.correctWords, 9999);
        expect(result.extraWords, 2);
        expect(result.missedWords, 1);
        expect(result.tokens.skip(9998).map((t) => (t.word, t.op)), [
          ('new', DictationWordDiffOp.extra),
          ('Word9998!', DictationWordDiffOp.correct),
          ('Word9999!', DictationWordDiffOp.missed),
          ('other', DictationWordDiffOp.extra),
        ]);
      },
    );

    test('repeated words align from the end before scoring the prefix', () {
      final result = computeDictationDiff('One ONE! two', 'one Two');
      expect(result.tokens.map((t) => (t.word, t.op)), [
        ('One', DictationWordDiffOp.missed),
        ('ONE!', DictationWordDiffOp.correct),
        ('two', DictationWordDiffOp.correct),
      ]);
      expect(result.accuracy, 67);
    });

    test('returns 100% accuracy and correct tokens for identical input', () {
      final res = computeDictationDiff('Hello, world!', 'hello WORLD');
      expect(res.accuracy, 100);
      expect(res.correctWords, 2);
      expect(res.missedWords, 0);
      expect(res.extraWords, 0);
      expect(res.tokens.map((t) => (t.word, t.op)), [
        ('Hello,', DictationWordDiffOp.correct),
        ('world!', DictationWordDiffOp.correct),
      ]);
    });

    test('handles missed and extra tokens correctly', () {
      final res = computeDictationDiff('the quick brown fox', 'the fast fox');
      expect(res.correctWords, 2);
      expect(res.missedWords, 2);
      expect(res.extraWords, 1);
      expect(res.accuracy, 40);

      expect(
        res.tokens.any(
          (t) => t.word == 'quick' && t.op == DictationWordDiffOp.missed,
        ),
        isTrue,
      );
      expect(
        res.tokens.any(
          (t) => t.word == 'brown' && t.op == DictationWordDiffOp.missed,
        ),
        isTrue,
      );
      expect(
        res.tokens.any(
          (t) => t.word == 'fast' && t.op == DictationWordDiffOp.extra,
        ),
        isTrue,
      );
      expect(
        res.tokens.any(
          (t) => t.word == 'the' && t.op == DictationWordDiffOp.correct,
        ),
        isTrue,
      );
      expect(
        res.tokens.any(
          (t) => t.word == 'fox' && t.op == DictationWordDiffOp.correct,
        ),
        isTrue,
      );
    });

    test('handles completely empty input and reference', () {
      final resEmpty = computeDictationDiff('', '');
      expect(resEmpty.accuracy, 100);
      expect(resEmpty.tokens, isEmpty);

      final resMissed = computeDictationDiff('hello world', '');
      expect(resMissed.accuracy, 0);
      expect(resMissed.missedWords, 2);
      expect(resMissed.correctWords, 0);
    });

    test(
      'ignores standalone dashes and punctuation in accuracy calculation',
      () {
        final res = computeDictationDiff('Hello — world', 'hello world');
        expect(res.accuracy, 100);
        expect(res.correctWords, 2);
        expect(res.missedWords, 0);
        expect(res.extraWords, 0);
        expect(res.tokens.map((t) => t.word), ['Hello', 'world']);
      },
    );
  });
}
