import 'package:enjoy_player/domain/subtitle/subtitle_markup_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parseSubtitleMarkup strips font tags and preserves hex colors', () {
    const input =
        '<font color="#ffffff">Hello </font><font color="#00ffff">world</font>';
    final segs = parseSubtitleMarkup(input);
    expect(segs.length, 2);
    expect(segs[0].text, 'Hello ');
    expect(segs[0].colorArgb, 0xFFFFFFFF);
    expect(segs[1].text, 'world');
    expect(segs[1].colorArgb, 0xFF00FFFF);
  });

  test('parseSubtitleMarkup handles nested bold inside font', () {
    const input = '<font color="#ffff00"><b>Bold</b></font>';
    final segs = parseSubtitleMarkup(input);
    expect(segs.single.text, 'Bold');
    expect(segs.single.colorArgb, 0xFFFFFF00);
    expect(segs.single.bold, isTrue);
  });

  test('plainTextFromSubtitleMarkup strips font size tags', () {
    const input = '<font size="54">JUST \'CAUSE I DON\'T</font>';
    expect(plainTextFromSubtitleMarkup(input), "JUST 'CAUSE I DON'T");
  });

  test('parseSubtitleColorToArgb ignores malformed hex without throwing', () {
    expect(parseSubtitleColorToArgb('#xyz'), isNull);
    expect(parseSubtitleColorToArgb('#zzzzzz'), isNull);
    expect(parseSubtitleColorToArgb('#1234567z'), isNull);
    final segs = parseSubtitleMarkup('<font color="#xyz">Safe</font>');
    expect(segs.single.text, 'Safe');
    expect(segs.single.colorArgb, isNull);
  });

  test('subtitleTextHasMarkup detects markup tokens without parsing', () {
    expect(subtitleTextHasMarkup('Plain cue text'), isFalse);
    expect(subtitleTextHasMarkup('Hello &amp; welcome'), isTrue);
    expect(subtitleTextHasMarkup('<b>Bold</b>'), isTrue);
  });
}
