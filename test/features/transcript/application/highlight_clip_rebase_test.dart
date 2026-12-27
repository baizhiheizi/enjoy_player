import 'package:enjoy_player/features/transcript/application/highlight_clip_rebase.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('buildHighlightClipPlan', () {
    test('returns empty plan for empty or invalid cues', () {
      final plan = buildHighlightClipPlan(const [
        HighlightClipSourceCue(startMs: 1000, endMs: 1000, text: 'zero'),
        HighlightClipSourceCue(startMs: 2000, endMs: 1500, text: 'reversed'),
        HighlightClipSourceCue(startMs: -100, endMs: 500, text: 'negative'),
      ]);
      expect(plan.audioRanges, isEmpty);
      expect(plan.primaryLines, isEmpty);
      expect(plan.secondaryLines, isEmpty);
      expect(plan.totalDurationMs, 0);
    });

    test('sorts cues and rebases disjoint ranges to 0 ms', () {
      final plan = buildHighlightClipPlan(const [
        HighlightClipSourceCue(
          startMs: 12000,
          endMs: 15000,
          text: 'Second phrase.',
          translation: '第二句。',
        ),
        HighlightClipSourceCue(
          startMs: 3000,
          endMs: 5500,
          text: 'First phrase.',
          translation: '第一句。',
        ),
      ]);

      expect(plan.audioRanges, const [
        ClipAudioRange(startMs: 3000, endMs: 5500),
        ClipAudioRange(startMs: 12000, endMs: 15000),
      ]);
      expect(plan.primaryLines.map((l) => (l.startMs, l.durationMs, l.text)), [
        (0, 2500, 'First phrase.'),
        (2500, 3000, 'Second phrase.'),
      ]);
      expect(
        plan.secondaryLines.map((l) => (l.startMs, l.durationMs, l.text)),
        [(0, 2500, '第一句。'), (2500, 3000, '第二句。')],
      );
      expect(plan.totalDurationMs, 5500);
      expect(
        plan.combinedBilingualText,
        'First phrase.\n第一句。\n\nSecond phrase.\n第二句。',
      );
    });

    test(
      'merges overlapping and contiguous ranges without duplicating audio',
      () {
        final plan = buildHighlightClipPlan(const [
          HighlightClipSourceCue(
            startMs: 1000,
            endMs: 4000,
            text: 'Hold on.',
            translation: '等一下。',
          ),
          HighlightClipSourceCue(
            startMs: 2500,
            endMs: 6000,
            text: 'Let me check.',
            translation: '让我看看。',
          ),
          HighlightClipSourceCue(
            startMs: 6000,
            endMs: 8000,
            text: 'Let me check.',
            translation: '让我看看。',
          ),
        ]);

        expect(plan.audioRanges, const [
          ClipAudioRange(startMs: 1000, endMs: 8000),
        ]);
        expect(plan.primaryLines, hasLength(1));
        expect(plan.primaryLines.first.startMs, 0);
        expect(plan.primaryLines.first.durationMs, 7000);
        expect(plan.primaryLines.first.text, 'Hold on. Let me check.');
        expect(plan.secondaryLines.first.text, '等一下。 让我看看。');
        expect(plan.totalDurationMs, 7000);
      },
    );
  });
}
