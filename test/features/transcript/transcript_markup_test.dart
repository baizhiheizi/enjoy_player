import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:enjoy_player/core/utils/time_format.dart';
import 'package:enjoy_player/domain/subtitle/current_transcript_word.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_markup.dart';

String? _highlightedPlain(InlineSpan span) {
  final buf = StringBuffer();
  void walk(InlineSpan node) {
    if (node is TextSpan) {
      if (node.style?.backgroundColor != null && node.text != null) {
        buf.write(node.text);
      }
      node.children?.forEach(walk);
    }
  }

  walk(span);
  return buf.isEmpty ? null : buf.toString();
}

String _plain(InlineSpan span) {
  final buf = StringBuffer();
  void walk(InlineSpan node) {
    if (node is TextSpan) {
      if (node.text != null) buf.write(node.text);
      node.children?.forEach(walk);
    }
  }

  walk(span);
  return buf.toString();
}

void main() {
  const base = TextStyle(fontSize: 16);
  const fill = Color(0xFF112233);

  test('optional highlight range tints the located substring', () {
    final span = transcriptMarkupToTextSpan(
      'Hello world',
      base,
      defaultColor: Colors.white,
      highlightRange: const WordTextRange(start: 0, end: 5),
      highlightFill: fill,
    );
    expect(_plain(span), 'Hello world');
    expect(_highlightedPlain(span), 'Hello');
  });

  test('highlight keeps SSA markup text and styles', () {
    final span = transcriptMarkupToTextSpan(
      '<b>Hello</b> world',
      base,
      defaultColor: Colors.white,
      highlightRange: const WordTextRange(start: 6, end: 11),
      highlightFill: fill,
    );
    expect(_plain(span), 'Hello world');
    expect(_highlightedPlain(span), 'world');
    expect(_plain(span), isNot(contains('həˈloʊ')));
  });

  test('phone strings never appear in markup output', () {
    final span = transcriptMarkupToTextSpan(
      'Hello world',
      base,
      defaultColor: Colors.white,
      highlightRange: const WordTextRange(start: 0, end: 5),
      highlightFill: fill,
    );
    expect(_plain(span), isNot(contains('æ̃ˈxyz')));
    expect(_plain(span), isNot(contains('həˈloʊ')));
  });

  group('formatTranscriptTimestampMs', () {
    test('matches formatDurationHmsMs across the h:mm:ss degradation', () {
      expect(formatTranscriptTimestampMs(0), '0:00');
      expect(formatTranscriptTimestampMs(999), '0:00');
      expect(formatTranscriptTimestampMs(59 * 1000), '0:59');
      expect(formatTranscriptTimestampMs(59 * 1000 + 999), '0:59');
      expect(formatTranscriptTimestampMs(60 * 1000), '1:00');
      expect(formatTranscriptTimestampMs(62 * 1000), '1:02');
      expect(formatTranscriptTimestampMs(3600 * 1000), '1:00:00');
      expect(
        formatTranscriptTimestampMs((2 * 3600 + 3 * 60 + 4) * 1000),
        '2:03:04',
      );
      for (final ms in [0, 1, 999, 1000, 59999, 60000, 3599999, 3600000]) {
        expect(formatTranscriptTimestampMs(ms), formatDurationHmsMs(ms));
      }
    });

    test('clamps negative and oversized inputs', () {
      expect(formatTranscriptTimestampMs(-1), '0:00');
      expect(formatTranscriptTimestampMs(-3600 * 1000), '0:00');
      expect(
        formatTranscriptTimestampMs(1 << 30),
        formatDurationHmsMs(1 << 30),
      );
      expect(
        formatTranscriptTimestampMs((1 << 30) + 60 * 1000),
        formatDurationHmsMs(1 << 30),
      );
    });
  });

  test('missing range or fill leaves text unhighlighted', () {
    final span = transcriptMarkupToTextSpan(
      'Hello world',
      base,
      defaultColor: Colors.white,
    );
    expect(_highlightedPlain(span), isNull);
    expect(_plain(span), 'Hello world');
  });
}
