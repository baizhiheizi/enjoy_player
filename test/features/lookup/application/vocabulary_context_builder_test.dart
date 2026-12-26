import 'package:enjoy_player/data/subtitle/transcript_line.dart';
import 'package:enjoy_player/features/lookup/application/vocabulary_context_builder.dart';
import 'package:enjoy_player/core/echo/echo_state.dart';
import 'package:flutter_test/flutter_test.dart';

TranscriptLine _line(String text, {int startMs = 0, int durationMs = 1000}) =>
    TranscriptLine(text: text, startMs: startMs, durationMs: durationMs);

void main() {
  group('plainCueText', () {
    test('strips HTML tags and collapses whitespace', () {
      expect(plainCueText('<i>hello</i>  world'), 'hello world');
    });

    test('handles plain text', () {
      expect(plainCueText('hello world'), 'hello world');
    });

    test('handles empty / whitespace', () {
      expect(plainCueText(''), '');
      expect(plainCueText('   '), '');
      expect(plainCueText('\n\n\n'), '');
    });

    test('handles nested tags', () {
      expect(plainCueText('<b>hi <i>there</i></b>'), 'hi there');
    });
  });

  group('expandContextLines', () {
    test('returns same range when radius is 0', () {
      final r = expandContextLines(2, 2, 10, radius: 0);
      expect(r.startArrayIndex, 2);
      expect(r.endArrayIndex, 2);
    });

    test('expands symmetrically by default', () {
      final r = expandContextLines(5, 5, 20);
      expect(r.startArrayIndex, 2);
      expect(r.endArrayIndex, 8);
    });

    test('respects start boundary (cannot go below 0)', () {
      final r = expandContextLines(0, 0, 20);
      expect(r.startArrayIndex, 0);
      expect(r.endArrayIndex, 3);
    });

    test('respects end boundary (cannot go past lineCount-1)', () {
      final r = expandContextLines(17, 17, 20);
      expect(r.startArrayIndex, 14);
      expect(r.endArrayIndex, 19);
    });

    test('expands a non-zero seed range symmetrically', () {
      final r = expandContextLines(3, 5, 20);
      expect(r.startArrayIndex, 0);
      expect(r.endArrayIndex, 8);
    });

    test('handles single-line transcript', () {
      final r = expandContextLines(0, 0, 1);
      expect(r.startArrayIndex, 0);
      expect(r.endArrayIndex, 0);
    });

    test('respects the available distance at end of transcript', () {
      final r = expandContextLines(15, 15, 20);
      expect(r.startArrayIndex, 12);
      expect(r.endArrayIndex, 18);
    });
  });

  group('isMoreThanOneSentence', () {
    test('false for single-sentence text', () {
      expect(isMoreThanOneSentence('Hello there.', 'en'), isFalse);
    });

    test('true for multi-sentence text', () {
      expect(isMoreThanOneSentence('First. Second sentence.', 'en'), isTrue);
    });

    test('true for one terminator plus extra content', () {
      expect(isMoreThanOneSentence('Hello. And then more text', 'en'), isTrue);
    });

    test('false for no terminators (returns false)', () {
      expect(isMoreThanOneSentence('no punctuation here', 'en'), isFalse);
    });

    test('handles Chinese fullwidth punctuation', () {
      expect(isMoreThanOneSentence('你好。 今天。', 'zh-CN'), isTrue);
      expect(isMoreThanOneSentence('你好。', 'zh-CN'), isFalse);
    });

    test('false for a single sentence', () {
      expect(isMoreThanOneSentence('Hello world.', 'en'), isFalse);
    });

    test('true for two sentences', () {
      expect(isMoreThanOneSentence('Hello world. How are you?', 'en'), isTrue);
    });

    test('true for a sentence plus trailing fragment', () {
      expect(isMoreThanOneSentence('Hello world. How', 'en'), isTrue);
    });

    test('false when there is no terminator', () {
      expect(isMoreThanOneSentence('Hello world', 'en'), isFalse);
    });
  });

  group('resolveVocabularyContextSpan', () {
    test('returns null for empty lines', () {
      final r = resolveVocabularyContextSpan(
        lines: const [],
        echo: EchoState.inactive,
        currentTimeSeconds: 0,
        primaryLanguage: 'en',
      );
      expect(r, isNull);
    });

    test('returns null when no seed line can be derived', () {
      final r = resolveVocabularyContextSpan(
        lines: [_line('hello world')],
        echo: EchoState.inactive,
        currentTimeSeconds: -100,
        primaryLanguage: 'en',
      );
      expect(r, isNull);
    });

    test('returns the bounded window when transcript has no punctuation', () {
      final r = resolveVocabularyContextSpan(
        lines: [
          _line('no punctuation line', startMs: 0),
          _line('another unterminated line', startMs: 1000),
        ],
        echo: EchoState.inactive,
        currentTimeSeconds: 0,
        primaryLanguage: 'en',
      );
      expect(r, isNotNull);
      expect(r!.text, contains('no punctuation'));
    });

    test('selects a single sentence around the seed cue', () {
      final lines = [
        _line('First sentence ends here.', startMs: 0),
        _line('Second sentence here too.', startMs: 1000),
        _line('Third one is here.', startMs: 2000),
      ];
      final r = resolveVocabularyContextSpan(
        lines: lines,
        echo: EchoState.inactive,
        currentTimeSeconds: 1.0,
        primaryLanguage: 'en',
      );
      expect(r, isNotNull);
      expect(r!.text, 'Second sentence here too.');
      expect(r.startLineIndex, 1);
      expect(r.endLineIndex, 1);
    });

    test('echo region with multiple sentences returns the full echo', () {
      final lines = [
        _line('Alpha sentence.', startMs: 0),
        _line('Beta sentence.', startMs: 1000),
        _line('Gamma sentence.', startMs: 2000),
      ];
      final r = resolveVocabularyContextSpan(
        lines: lines,
        echo: const EchoState(
          active: true,
          startLineIndex: 0,
          endLineIndex: 1,
          startTimeSeconds: 0,
          endTimeSeconds: 2.0,
        ),
        currentTimeSeconds: 1.0,
        primaryLanguage: 'en',
      );
      expect(r, isNotNull);
      expect(r!.text, 'Alpha sentence. Beta sentence.');
    });

    test('echo with only one sentence falls through to seed-line path', () {
      final lines = [
        _line('Just one line, no terminator here', startMs: 0),
        _line('And here another without end', startMs: 1000),
      ];
      final r = resolveVocabularyContextSpan(
        lines: lines,
        echo: const EchoState(
          active: true,
          startLineIndex: 0,
          endLineIndex: 0,
          startTimeSeconds: 0,
          endTimeSeconds: 1.0,
        ),
        currentTimeSeconds: 0.5,
        primaryLanguage: 'en',
      );
      expect(r, isNotNull);
    });

    test('ignores echo with invalid line indices', () {
      final lines = [
        _line('First line here.', startMs: 0),
        _line('Second line here.', startMs: 1000),
      ];
      final r = resolveVocabularyContextSpan(
        lines: lines,
        echo: const EchoState(
          active: true,
          startLineIndex: -1,
          endLineIndex: 5,
          startTimeSeconds: 0,
          endTimeSeconds: 1.0,
        ),
        currentTimeSeconds: 0.5,
        primaryLanguage: 'en',
      );
      expect(r, isNotNull);
      expect(r!.text, 'First line here.');
    });

    test('seed echo fallback when currentTimeSeconds is before any cue', () {
      final lines = [
        _line('Alpha sentence.', startMs: 1000),
        _line('Beta sentence.', startMs: 2000),
      ];
      final r = resolveVocabularyContextSpan(
        lines: lines,
        echo: const EchoState(
          active: true,
          startLineIndex: 0,
          endLineIndex: 0,
          startTimeSeconds: 1.0,
          endTimeSeconds: 2.0,
        ),
        currentTimeSeconds: -100,
        primaryLanguage: 'en',
      );
      expect(r, isNotNull);
    });

    test('tapped cue wins over stale playback position (echo boundary)', () {
      final lines = [
        _line('We have to identify the systems that unlock.', startMs: 0),
        _line(
          'The places where one smart move creates ripple effects.',
          startMs: 1000,
        ),
        _line('And the loop continues onward.', startMs: 2000),
      ];
      final r = resolveVocabularyContextSpan(
        lines: lines,
        echo: const EchoState(
          active: true,
          startLineIndex: 1,
          endLineIndex: 1,
          startTimeSeconds: 1.0,
          endTimeSeconds: 2.0,
        ),
        currentTimeSeconds: 0.5,
        primaryLanguage: 'en',
        seedLineIndex: 1,
      );
      expect(r, isNotNull);
      expect(r!.startLineIndex, 1);
      expect(r.endLineIndex, 1);
      expect(r.text, 'The places where one smart move creates ripple effects.');
    });

    test('seed outside the echo region uses the tapped sentence', () {
      final lines = [
        _line('Alpha sentence.', startMs: 0),
        _line('Beta sentence.', startMs: 1000),
        _line('Gamma sentence.', startMs: 2000),
      ];
      final r = resolveVocabularyContextSpan(
        lines: lines,
        echo: const EchoState(
          active: true,
          startLineIndex: 0,
          endLineIndex: 1,
          startTimeSeconds: 0,
          endTimeSeconds: 2.0,
        ),
        currentTimeSeconds: 0.5,
        primaryLanguage: 'en',
        seedLineIndex: 2,
      );
      expect(r, isNotNull);
      expect(r!.text, 'Gamma sentence.');
      expect(r.startLineIndex, 2);
      expect(r.endLineIndex, 2);
    });

    test('out-of-range tapped seed falls back to position-active cue', () {
      final lines = [
        _line('First sentence ends here.', startMs: 0),
        _line('Second sentence here too.', startMs: 1000),
      ];
      final r = resolveVocabularyContextSpan(
        lines: lines,
        echo: EchoState.inactive,
        currentTimeSeconds: 1.0,
        primaryLanguage: 'en',
        seedLineIndex: 99,
      );
      expect(r, isNotNull);
      expect(r!.text, 'Second sentence here too.');
    });
  });

  group('resolveVocabularyContextSpan text selection', () {
    test('echo with multiple sentences uses the full echo region', () {
      final lines = <TranscriptLine>[
        _line('Hello world.', startMs: 0),
        _line('How are you?', startMs: 1000),
        _line('Goodbye.', startMs: 2000),
      ];
      const echo = EchoState(
        active: true,
        startLineIndex: 0,
        endLineIndex: 1,
        startTimeSeconds: 0,
        endTimeSeconds: 2,
      );
      final ctx = resolveVocabularyContextSpan(
        lines: lines,
        echo: echo,
        currentTimeSeconds: 0.5,
        primaryLanguage: 'en',
      )?.text;
      expect(ctx, 'Hello world. How are you?');
    });

    test(
      'echo with one incomplete sentence expands outside echo to complete it',
      () {
        final lines = <TranscriptLine>[
          _line('She said hello', startMs: 0),
          _line('to the whole room.', startMs: 1000),
          _line('Then she left.', startMs: 2000),
        ];
        const echo = EchoState(
          active: true,
          startLineIndex: 0,
          endLineIndex: 0,
          startTimeSeconds: 0,
          endTimeSeconds: 1,
        );
        final ctx = resolveVocabularyContextSpan(
          lines: lines,
          echo: echo,
          currentTimeSeconds: 0.2,
          primaryLanguage: 'en',
        )?.text;
        expect(ctx, 'She said hello to the whole room.');
      },
    );

    test(
      'multi-line echo that is still one sentence expands to that sentence',
      () {
        final lines = <TranscriptLine>[
          _line('Prev ends here.', startMs: 0),
          _line('She said hello', startMs: 1000),
          _line('to the whole room.', startMs: 2000),
          _line('After that.', startMs: 3000),
        ];
        const echo = EchoState(
          active: true,
          startLineIndex: 1,
          endLineIndex: 2,
          startTimeSeconds: 1,
          endTimeSeconds: 3,
        );
        final ctx = resolveVocabularyContextSpan(
          lines: lines,
          echo: echo,
          currentTimeSeconds: 1.5,
          primaryLanguage: 'en',
        )?.text;
        expect(ctx, 'She said hello to the whole room.');
      },
    );

    test(
      'without punctuation uses bounded ±radius window around active line',
      () {
        final lines = <TranscriptLine>[
          for (var i = 0; i < 5; i++) _line('line$i', startMs: i * 1000),
        ];
        const echo = EchoState(
          active: true,
          startLineIndex: 0,
          endLineIndex: 1,
          startTimeSeconds: 0,
          endTimeSeconds: 2,
        );
        final span = resolveVocabularyContextSpan(
          lines: lines,
          echo: echo,
          currentTimeSeconds: 0,
          primaryLanguage: 'en',
        );
        expect(span, isNotNull);
        expect(span!.startLineIndex, 0);
        expect(span.endLineIndex, kVocabularyContextLineRadius);
        expect(span.text, 'line0 line1 line2 line3');
      },
    );

    test('large unpunctuated echo does not become the full transcript', () {
      final lines = <TranscriptLine>[
        for (var i = 0; i < 20; i++) _line('cue$i', startMs: i * 1000),
      ];
      const echo = EchoState(
        active: true,
        startLineIndex: 0,
        endLineIndex: 19,
        startTimeSeconds: 0,
        endTimeSeconds: 20,
      );
      final span = resolveVocabularyContextSpan(
        lines: lines,
        echo: echo,
        currentTimeSeconds: 10.5,
        primaryLanguage: 'en',
      );
      expect(span, isNotNull);
      final lineCount = span!.endLineIndex - span.startLineIndex + 1;
      expect(
        lineCount,
        lessThanOrEqualTo(1 + 2 * kVocabularyContextLineRadius),
      );
      expect(span.startLineIndex, 10 - kVocabularyContextLineRadius);
      expect(span.endLineIndex, 10 + kVocabularyContextLineRadius);
      expect(span.text.contains('cue0'), isFalse);
      expect(span.text.contains('cue19'), isFalse);
    });

    test('single active line expands to sentence when possible', () {
      final lines = <TranscriptLine>[
        _line('Prev line.', startMs: 0, durationMs: 900),
        _line('Hello world.', startMs: 900, durationMs: 2000),
        _line('After line.', startMs: 2900, durationMs: 1000),
      ];
      const echo = EchoState.inactive;
      final ctx = resolveVocabularyContextSpan(
        lines: lines,
        echo: echo,
        currentTimeSeconds: 1.0,
        primaryLanguage: 'en',
      )?.text;
      expect(ctx, 'Hello world.');
    });

    test('inactive echo expands across lines to complete a sentence', () {
      final lines = <TranscriptLine>[
        _line('She said hello', startMs: 0, durationMs: 1000),
        _line('to the whole room.', startMs: 1000, durationMs: 1000),
        _line('Then she left.', startMs: 2000, durationMs: 1000),
      ];
      const echo = EchoState.inactive;
      final ctx = resolveVocabularyContextSpan(
        lines: lines,
        echo: echo,
        currentTimeSeconds: 0.5,
        primaryLanguage: 'en',
      )?.text;
      expect(ctx, 'She said hello to the whole room.');
    });
  });
}
