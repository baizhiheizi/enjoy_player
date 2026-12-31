@Tags(['perf'])
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:forced_alignment/src/constants.dart';
import 'package:forced_alignment/src/dtw/windowed_dtw.dart';
import 'package:forced_alignment/src/mfcc/mfcc_extractor.dart';

MfccFrames _syntheticFrames(int frameCount, int stride, int seedOffset) {
  final data = Float64List(frameCount * stride);
  for (var i = 0; i < frameCount; i++) {
    final base = i * stride;
    for (var c = 0; c < stride; c++) {
      data[base + c] = math.sin((i + seedOffset) * 0.03 * (c + 1));
    }
  }
  return MfccFrames(data: data, stride: stride, frameCount: frameCount);
}

void main() {
  test(
    'bench: 60s windowed DTW (6000x6000 frames)',
    skip: 'Local-only microbenchmark; run with --run-skipped.',
    () {
      const frames = 6000;
      const stride = kCepstralCoefficientCount;
      final ref = _syntheticFrames(frames, stride, 0);
      final src = _syntheticFrames(frames, stride, 17);
      final maxDrift =
          (kSakoeChibaMaxDriftSeconds / kMfccPresetMedium.hopSeconds).round();

      final warmup = mapReferenceFramesToSource(
        _syntheticFrames(200, stride, 0),
        _syntheticFrames(200, stride, 5),
        windowPct: kSakoeChibaWindowPct,
        maxDriftFrames: maxDrift,
      );
      expect(warmup, hasLength(200));

      final sw = Stopwatch()..start();
      final mapped = mapReferenceFramesToSource(
        ref,
        src,
        windowPct: kSakoeChibaWindowPct,
        maxDriftFrames: maxDrift,
      );
      sw.stop();
      expect(mapped, hasLength(frames));
      // Manual perf benchmark prints timing summary to test output.
      // ignore: avoid_print
      print(
        'dtw 60s frames=${frames}x$frames maxDrift=$maxDrift '
        'elapsedMs=${sw.elapsedMilliseconds}',
      );
    },
  );
}
