import 'package:flutter_test/flutter_test.dart';
import 'package:forced_alignment/forced_alignment.dart';

import 'package:enjoy_player/data/subtitle/alignment_word_entries.dart';

TimelineEntry _entry(
  TimelineEntryType type,
  String text, {
  List<TimelineEntry>? timeline,
  double start = 0,
  double end = 1,
}) {
  return TimelineEntry(
    type: type,
    text: text,
    startTime: start,
    endTime: end,
    timeline: timeline,
  );
}

TimelineEntry _word(String text, {List<TimelineEntry>? phones}) {
  return _entry(TimelineEntryType.word, text, timeline: phones);
}

AlignmentResult _result({
  required List<TimelineEntry> timeline,
  required List<TimelineEntry> wordTimeline,
}) {
  return AlignmentResult(
    timeline: timeline,
    wordTimeline: wordTimeline,
    transcript: '',
    language: 'en-US',
    durationSeconds: 2,
  );
}

void main() {
  group('collectAlignmentWords', () {
    test('collects non-empty words depth-first and skips blank words', () {
      final root = _entry(
        TimelineEntryType.segment,
        'Hello world',
        timeline: [
          _word('Hello'),
          _entry(
            TimelineEntryType.sentence,
            'world',
            timeline: [_word('  '), _word('world')],
          ),
          _entry(TimelineEntryType.segment, 'no children'),
        ],
      );

      final words = collectAlignmentWords(root);
      expect(words.map((w) => w.text), ['Hello', 'world']);
    });

    test('does not descend into a word node', () {
      final root = _word('outer', phones: [_word('inner')]);

      final words = collectAlignmentWords(root);
      expect(words.map((w) => w.text), ['outer']);
    });

    test('does not descend into a blank word node', () {
      final root = _word('   ', phones: [_word('inner')]);

      expect(collectAlignmentWords(root), isEmpty);
    });
  });

  group('alignmentWordEntries', () {
    test('prefers tree words over the wordTimeline fallback', () {
      final result = _result(
        timeline: [
          _entry(
            TimelineEntryType.segment,
            'Hello',
            timeline: [_word('Hello')],
          ),
        ],
        wordTimeline: [_word('fallback')],
      );

      final words = alignmentWordEntries(result);
      expect(words.map((w) => w.text), ['Hello']);
    });

    test(
      'drops empty-text and non-word fallback entries when the tree is empty',
      () {
        final result = _result(
          timeline: [
            _entry(TimelineEntryType.segment, 'Hello', timeline: [_word('')]),
          ],
          wordTimeline: [
            _word('Hello'),
            _word(''),
            _word('   '),
            _entry(TimelineEntryType.phone, 'h'),
            _entry(TimelineEntryType.segment, 'segment'),
            _word('world'),
          ],
        );

        final words = alignmentWordEntries(result);
        expect(words.map((w) => w.text), ['Hello', 'world']);
      },
    );
  });

  group('phoneEntriesOf', () {
    test('keeps non-empty phone children only', () {
      final word = _word(
        'Hello',
        phones: [
          _entry(TimelineEntryType.phone, 'h'),
          _entry(TimelineEntryType.phone, '  '),
          _entry(TimelineEntryType.word, 'nested'),
          _entry(TimelineEntryType.phone, ' ə '),
        ],
      );

      final phones = phoneEntriesOf(word);
      expect(phones.map((p) => p.text), ['h', ' ə ']);
    });

    test('returns empty for a word without a child timeline', () {
      expect(phoneEntriesOf(_word('Hello')), isEmpty);
      expect(phoneEntriesOf(_word('Hello', phones: const [])), isEmpty);
    });
  });
}
