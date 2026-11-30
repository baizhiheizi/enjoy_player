import 'package:flutter_test/flutter_test.dart';

import 'package:enjoy_player/data/subtitle/transcript_line.dart';
import 'package:enjoy_player/features/lookup/application/vocabulary_context_builder.dart';
import 'package:enjoy_player/features/player/application/echo_mode_provider.dart';
import 'package:enjoy_player/features/vocabulary/application/media_vocabulary_context_builder.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_models.dart';

void main() {
  group('mediaVocabularyContextFromSpan', () {
    test('multi-sentence echo keeps full region and spans locator ms', () {
      final lines = <TranscriptLine>[
        const TranscriptLine(
          text: 'Hello world.',
          startMs: 1000,
          durationMs: 500,
        ),
        const TranscriptLine(
          text: 'How are you?',
          startMs: 1500,
          durationMs: 500,
        ),
        const TranscriptLine(text: 'Bye.', startMs: 2000, durationMs: 500),
      ];
      const echo = EchoState(
        active: true,
        startLineIndex: 0,
        endLineIndex: 1,
        startTimeSeconds: 1,
        endTimeSeconds: 2,
      );
      final span = resolveVocabularyContextSpan(
        lines: lines,
        echo: echo,
        currentTimeSeconds: 1.2,
        primaryLanguage: 'en',
      );
      final ctx = mediaVocabularyContextFromSpan(
        span: span,
        lines: lines,
        sourceType: VocabularySourceType.video,
        sourceId: 'media-1',
      );
      expect(ctx, isNotNull);
      expect(ctx!.text, 'Hello world. How are you?');
      expect(ctx.sourceType, VocabularySourceType.video);
      expect(ctx.sourceId, 'media-1');
      expect(ctx.locator.start, 1000);
      expect(ctx.locator.duration, 1000);
    });

    test('inactive echo expands around active line', () {
      final lines = <TranscriptLine>[
        const TranscriptLine(
          text: 'Hello world. ',
          startMs: 0,
          durationMs: 2000,
        ),
        const TranscriptLine(text: 'After.', startMs: 2000, durationMs: 1000),
      ];
      const echo = EchoState.inactive;
      final span = resolveVocabularyContextSpan(
        lines: lines,
        echo: echo,
        currentTimeSeconds: 0.5,
        primaryLanguage: 'en',
      );
      final ctx = mediaVocabularyContextFromSpan(
        span: span,
        lines: lines,
        sourceType: VocabularySourceType.audio,
        sourceId: 'audio-1',
      );
      expect(ctx, isNotNull);
      expect(ctx!.text.isNotEmpty, isTrue);
      expect(ctx.locator.start, greaterThanOrEqualTo(0));
      expect(ctx.locator.duration, greaterThanOrEqualTo(0));
    });

    test('tapped seed aligns text and locator on the same cue', () {
      final lines = <TranscriptLine>[
        const TranscriptLine(
          text: 'We have to identify the systems that unlock.',
          startMs: 0,
          durationMs: 1500,
        ),
        const TranscriptLine(
          text: 'The places where one smart move ripples.',
          startMs: 1500,
          durationMs: 1000,
        ),
        const TranscriptLine(text: 'Carry on.', startMs: 2500, durationMs: 500),
      ];
      const echo = EchoState(
        active: true,
        startLineIndex: 1,
        endLineIndex: 1,
        startTimeSeconds: 1.5,
        endTimeSeconds: 2.5,
      );
      final span = resolveVocabularyContextSpan(
        lines: lines,
        echo: echo,
        currentTimeSeconds: 0.5,
        primaryLanguage: 'en',
        seedLineIndex: 1,
      );
      final ctx = mediaVocabularyContextFromSpan(
        span: span,
        lines: lines,
        sourceType: VocabularySourceType.video,
        sourceId: 'media-1',
      );
      expect(ctx, isNotNull);
      expect(ctx!.text, 'The places where one smart move ripples.');
      expect(ctx.locator.start, 1500);
      expect(ctx.locator.duration, 1000);
    });

    test('null span maps to null', () {
      final ctx = mediaVocabularyContextFromSpan(
        span: null,
        lines: const [],
        sourceType: VocabularySourceType.video,
        sourceId: 'media-1',
      );
      expect(ctx, isNull);
    });
  });
}
