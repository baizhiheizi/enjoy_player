import 'package:enjoy_player/data/subtitle/ass_parser.dart';
import 'package:enjoy_player/data/subtitle/bilingual_subtitle_splitter.dart';
import 'package:enjoy_player/data/subtitle/transcript_line.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('splitBilingualLines', () {
    test('splits English and Chinese multi-line cues using language hints', () {
      const cues = [
        TranscriptLine(
          text: '你好，世界\nHello world',
          startMs: 1000,
          durationMs: 2000,
        ),
        TranscriptLine(
          text: '能帮我一个忙吗？\nCould you give me a hand?',
          startMs: 3500,
          durationMs: 2500,
        ),
      ];

      final result = splitBilingualLines(
        cues,
        learningLanguage: 'en-US',
        nativeLanguage: 'zh-CN',
      );

      expect(result.isBilingual, isTrue);
      expect(result.detectedPrimaryLanguage, 'en');
      expect(result.detectedSecondaryLanguage, 'zh');
      expect(
        result.primaryLines.map((l) => l.text),
        orderedEquals(['Hello world', 'Could you give me a hand?']),
      );
      expect(
        result.secondaryLines.map((l) => l.text),
        orderedEquals(['你好，世界', '能帮我一个忙吗？']),
      );
    });

    test('supports swapping primary and translation tracks', () {
      const cues = [
        TranscriptLine(text: 'First cue\n第一句', startMs: 0, durationMs: 1000),
        TranscriptLine(
          text: 'Second cue\n第二句',
          startMs: 1000,
          durationMs: 1000,
        ),
      ];

      final result = splitBilingualLines(cues).swapped();
      expect(result.detectedPrimaryLanguage, 'zh');
      expect(result.detectedSecondaryLanguage, 'en');
      expect(result.primaryLines.first.text, '第一句');
      expect(result.secondaryLines.first.text, 'First cue');
    });

    test('distinguishes Japanese kana+kanji from Chinese han cues', () {
      const cues = [
        TranscriptLine(
          text: '今日はいい天気ですね\n今天天气真好啊',
          startMs: 0,
          durationMs: 2000,
        ),
        TranscriptLine(
          text: 'ちょっと待ってください\n请等一下',
          startMs: 2500,
          durationMs: 2000,
        ),
      ];

      final result = splitBilingualLines(
        cues,
        learningLanguage: 'ja',
        nativeLanguage: 'zh',
      );

      expect(result.isBilingual, isTrue);
      expect(result.detectedPrimaryLanguage, 'ja');
      expect(result.detectedSecondaryLanguage, 'zh');
      expect(result.primaryLines.first.text, '今日はいい天気ですね');
      expect(result.secondaryLines.first.text, '今天天气真好啊');
    });

    test('does not flag monolingual multi-line cues as bilingual', () {
      const cues = [
        TranscriptLine(
          text: 'Hello there\nhow are you?',
          startMs: 0,
          durationMs: 2000,
        ),
        TranscriptLine(
          text: 'I am doing well\nthanks for asking',
          startMs: 2500,
          durationMs: 2000,
        ),
      ];

      final result = splitBilingualLines(cues);
      expect(result.isBilingual, isFalse);
      expect(result.secondaryLines, isEmpty);
      expect(result.primaryLines, cues);
    });

    test('samplePairs matches cues by window when a monolingual cue leads', () {
      const cues = [
        TranscriptLine(text: 'Intro music', startMs: 0, durationMs: 1000),
        TranscriptLine(
          text: 'Hello world\n你好世界',
          startMs: 1500,
          durationMs: 2000,
        ),
        TranscriptLine(
          text: 'See you soon\n待会儿见',
          startMs: 4000,
          durationMs: 2000,
        ),
      ];

      final result = splitBilingualLines(
        cues,
        learningLanguage: 'en',
        nativeLanguage: 'zh',
      );
      expect(result.isBilingual, isTrue);
      final pairs = result.samplePairs();
      expect(pairs.map((p) => (p.primary, p.secondary)).toList(), [
        ('Hello world', '你好世界'),
        ('See you soon', '待会儿见'),
      ]);

      final swappedPairs = result.swapped().samplePairs();
      expect(swappedPairs.map((p) => (p.primary, p.secondary)).toList(), [
        ('你好世界', 'Hello world'),
        ('待会儿见', 'See you soon'),
      ]);
    });
  });

  group('splitBilingualAssEvents', () {
    test('pairs dual-style simultaneous ASS dialogue rows', () {
      const events = [
        AssDialogueEvent(
          layer: 0,
          startMs: 1000,
          endMs: 3000,
          style: 'ZH',
          name: '',
          text: '你准备好了吗？',
        ),
        AssDialogueEvent(
          layer: 1,
          startMs: 1000,
          endMs: 3000,
          style: 'EN',
          name: '',
          text: 'Are you ready?',
        ),
        AssDialogueEvent(
          layer: 0,
          startMs: 4000,
          endMs: 6000,
          style: 'ZH',
          name: '',
          text: '我们出发吧。',
        ),
        AssDialogueEvent(
          layer: 1,
          startMs: 4000,
          endMs: 6000,
          style: 'EN',
          name: '',
          text: "Let's head out.",
        ),
      ];

      final result = splitBilingualAssEvents(
        events,
        learningLanguage: 'en',
        nativeLanguage: 'zh',
      );

      expect(result.isBilingual, isTrue);
      expect(result.primaryLines.map((l) => l.text), [
        'Are you ready?',
        "Let's head out.",
      ]);
      expect(result.secondaryLines.map((l) => l.text), ['你准备好了吗？', '我们出发吧。']);
    });
  });
}
