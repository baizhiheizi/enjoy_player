import 'package:enjoy_player/data/subtitle/subtitle_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AssParser', () {
    test(
      'parses custom Format column order, line breaks, and override tags',
      () {
        const ass = '''
\uFEFF[Script Info]
Title: Sample ASS
ScriptType: v4.00+

[V4+ Styles]
Format: Name, Fontname, Fontsize
Style: Default,Arial,20

[Events]
Format: Start, End, Style, Layer, Name, MarginL, MarginR, MarginV, Effect, Text
Comment: 0:00:00.00,0:00:01.00,Default,0,,0,0,0,,Ignored comment
Dialogue: 0:00:05.50,0:00:08.25,EN,0,,0,0,0,,{\\an8\\pos(320,50)}Second\\Nline, with comma
Dialogue: 0:00:01.10,0:00:03.40,Bilingual,1,,0,0,0,,{\\i1}First{\\i0}\\n{\\c&H00FFFF&}你好\\h世界
Dialogue: 0:00:04.00,0:00:04.00,EN,0,,0,0,0,,Zero duration
''';

        final events = const AssParser().parseEvents(ass);
        expect(events, hasLength(2));

        expect(events[0].startMs, 1100);
        expect(events[0].endMs, 3400);
        expect(events[0].durationMs, 2300);
        expect(events[0].layer, 1);
        expect(events[0].style, 'Bilingual');
        expect(events[0].text, 'First\n你好 世界');

        expect(events[1].startMs, 5500);
        expect(events[1].endMs, 8250);
        expect(events[1].style, 'EN');
        expect(events[1].text, 'Second\nline, with comma');
      },
    );

    test('strips vector drawing commands while preserving dialogue text', () {
      const ass = r'''
[Events]
Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text
Dialogue: 0,0:00:01.00,0:00:02.00,Sign,,0,0,0,,{\p1}m 0 0 l 100 0 100 50{\p0}
Dialogue: 0,0:00:02.00,0:00:04.00,Main,,0,0,0,,Hello {\p1}m 0 0 l 10 10{\p0} world
''';

      final lines = const AssParser().parse(ass);
      expect(lines, hasLength(1));
      expect(lines.single.text, 'Hello world');
    });

    test('sorts out-of-order events by startMs, endMs, then layer', () {
      const ass = '''
[Events]
Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text
Dialogue: 2,0:00:01.00,0:00:03.00,Top,,0,0,0,,Layer 2
Dialogue: 0,0:00:01.00,0:00:03.00,Bottom,,0,0,0,,Layer 0
Dialogue: 0,0:00:01.00,0:00:02.00,Short,,0,0,0,,Shorter
Dialogue: 0,0:00:00.50,0:00:01.50,Intro,,0,0,0,,Earliest
''';

      final lines = const AssParser().parse(ass);
      expect(
        lines.map((line) => line.text),
        orderedEquals(['Earliest', 'Shorter', 'Layer 0', 'Layer 2']),
      );
    });

    test('handles SSA Marked column and CRLF endings', () {
      const ssa =
          '[Script Info]\r\nScriptType: v4.00\r\n\r\n'
          '[Events]\r\n'
          'Format: Marked, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text\r\n'
          'Dialogue: Marked=0,0:00:01.250,0:00:02.500,Default,,0000,0000,0000,,SSA cue\r\n';

      final lines = const SubtitleParserFacade().parseWithHint(
        ssa,
        fileName: 'clip.ssa',
      );
      expect(lines, hasLength(1));
      expect(lines.single.startMs, 1250);
      expect(lines.single.durationMs, 1250);
      expect(lines.single.text, 'SSA cue');
    });

    test('SubtitleParserFacade sniffs ASS content without extension', () {
      const ass = '''
[Script Info]
Title: Sniff

[Events]
Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text
Dialogue: 0,0:00:02.00,0:00:04.00,Default,,0,0,0,,Sniffed ASS
''';

      final lines = const SubtitleParserFacade().parse(ass);
      expect(lines, hasLength(1));
      expect(lines.single.text, 'Sniffed ASS');
      expect(lines.single.startMs, 2000);
    });
  });
}
