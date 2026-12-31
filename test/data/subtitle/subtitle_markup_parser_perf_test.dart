@Tags(['perf'])
library;

import 'dart:io';

import 'package:enjoy_player/domain/subtitle/subtitle_markup_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('bench (local only): subtitle markup plainText & parse on 5000 cues', () {
    final mode = Platform.environment['MARKUP_BENCH_MODE'] ?? 'opt';
    final plainCues = List<String>.generate(
      5000,
      (i) => 'Plain cue line $i without inline tags or entities',
    );
    final richCues = List<String>.generate(
      1000,
      (i) =>
          '<font color="#00ffff"><b>Line $i</b></font> with &amp; <i>markup</i>',
    );

    for (final c in plainCues.take(10)) {
      plainTextFromSubtitleMarkup(c);
    }

    final plainSw = Stopwatch()..start();
    var sink = 0;
    for (var pass = 0; pass < 10; pass++) {
      for (var i = 0; i < plainCues.length; i++) {
        final plain = mode == 'legacy'
            ? parseSubtitleMarkup(plainCues[i]).map((s) => s.text).join().trim()
            : plainTextFromSubtitleMarkup(plainCues[i]);
        sink += plain.length;
      }
    }
    plainSw.stop();

    final richSw = Stopwatch()..start();
    for (var pass = 0; pass < 10; pass++) {
      for (var i = 0; i < richCues.length; i++) {
        final segs = parseSubtitleMarkup(richCues[i]);
        sink += segs.length;
      }
    }
    richSw.stop();
    // ignore: avoid_print
    print(
      'subtitle markup bench ($mode): '
      'plain5000x10=${plainSw.elapsedMilliseconds}ms '
      'rich1000x10=${richSw.elapsedMilliseconds}ms sink=$sink',
    );
    expect(sink, greaterThan(0));
  }, skip: 'Local-only microbenchmark; run with --run-skipped.');
}
