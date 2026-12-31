import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:forced_alignment/forced_alignment.dart';
import 'package:forced_alignment/src/alignment_isolate.dart';
import 'package:forced_alignment/src/synth/espeak_synth_host.dart';

import 'helpers/fake_spoken_synthesizer.dart';

void main() {
  const synth = FakeSpokenSynthesizer(durationSeconds: 2);

  test(
    'consecutive align and alignSegments calls reuse one worker isolate',
    () async {
      final token = AlignmentCancelToken()..cancel();
      await align(
        sourcePcm16k: synth.synthesize(text: 'warmup', language: 'en-US').pcm,
        transcript: 'warmup',
        language: 'en-US',
        cancel: token,
        synthesizer: synth,
      );

      debugResetAlignWorkerStats();
      final pcm = synth.synthesize(text: 'hello world', language: 'en-US').pcm;

      final first = await align(
        sourcePcm16k: pcm,
        transcript: 'hello world',
        language: 'en-US',
        synthesizer: synth,
      );
      expect(first, isA<AlignmentSuccess>());
      final spawnsAfterFirst = debugAlignWorkerSpawnCount;
      expect(spawnsAfterFirst, lessThanOrEqualTo(1));

      for (var i = 0; i < 4; i++) {
        final next = await align(
          sourcePcm16k: pcm,
          transcript: 'hello world',
          language: 'en-US',
          synthesizer: synth,
        );
        expect(next, isA<AlignmentSuccess>());
      }

      final segOutcome = await alignSegments(
        sourcePcm16k: pcm,
        language: 'en-US',
        segments: const [
          AlignmentSegment(text: 'hello world', startTime: 0, endTime: 2),
        ],
        synthesizer: synth,
      );
      expect(segOutcome, isA<AlignmentSuccess>());
      expect(debugAlignWorkerSpawnCount, spawnsAfterFirst);
    },
  );

  test('worker respawns cleanly after timeout', () async {
    final pcm = synth.synthesize(text: 'hello world', language: 'en-US').pcm;
    final timedOut = await align(
      sourcePcm16k: pcm,
      transcript: 'hello world',
      language: 'en-US',
      timeout: const Duration(milliseconds: 1),
      synthesizer: synth,
    );
    expect(
      (timedOut as AlignmentFailed).failure.reason,
      AlignmentFailureReason.timedOut,
    );

    final spawnsBefore = debugAlignWorkerSpawnCount;
    final recovered = await align(
      sourcePcm16k: pcm,
      transcript: 'hello world',
      language: 'en-US',
      synthesizer: synth,
    );
    expect(recovered, isA<AlignmentSuccess>());
    expect(debugAlignWorkerSpawnCount, spawnsBefore + 1);
  });

  test('eSpeak batch synthesis reuses cached voice across 10 cues', () async {
    final results = await EspeakSynthHost.synthesizeBatch(
      texts: [for (var i = 0; i < 10; i++) 'hello world $i'],
      language: 'en-US',
      phonemesOnly: true,
    );
    expect(results, hasLength(10));
    for (final item in results) {
      expect(item, isA<ReferenceAudio>());
      expect((item as ReferenceAudio).words, isNotEmpty);
    }
  });

  test(
    'bench (local only): 20 consecutive align() calls on pooled worker',
    tags: 'perf',
    skip: 'Local-only microbenchmark; run with --run-skipped.',
    () async {
      final pcm = synth.synthesize(text: 'hello world', language: 'en-US').pcm;
      await align(
        sourcePcm16k: pcm,
        transcript: 'hello world',
        language: 'en-US',
        synthesizer: synth,
      );
      debugResetAlignWorkerStats();

      final sw = Stopwatch()..start();
      for (var i = 0; i < 20; i++) {
        final out = await align(
          sourcePcm16k: pcm,
          transcript: 'hello world',
          language: 'en-US',
          synthesizer: synth,
        );
        expect(out, isA<AlignmentSuccess>());
      }
      sw.stop();
      expect(debugAlignWorkerSpawnCount, 0);
      // Manual perf benchmark prints timing summary to test output.
      // ignore: avoid_print
      print(
        'align_pooled_20x2s totalMs=${sw.elapsedMilliseconds} '
        'perCallMs=${sw.elapsedMicroseconds / 20 / 1000}',
      );
    },
  );

  test(
    'bench (local only): int16ToAlignmentFloat32 30s 22050->16000Hz',
    tags: 'perf',
    skip: 'Local-only microbenchmark; run with --run-skipped.',
    () {
      const rate = 22050;
      final samples = Int16List(rate * 30);
      for (var i = 0; i < samples.length; i++) {
        samples[i] = ((i * 7919) % 65536) - 32768;
      }
      int16ToAlignmentFloat32(samples, rate);

      var sink = 0;
      final sw = Stopwatch()..start();
      for (var p = 0; p < 10; p++) {
        final out = int16ToAlignmentFloat32(samples, rate);
        sink = (sink + out.length + (out[100] * 1000).round()) & 0x7fffffff;
      }
      sw.stop();
      // Manual perf benchmark prints timing summary to test output.
      // ignore: avoid_print
      print(
        'resample_30s_10x totalMs=${sw.elapsedMilliseconds} '
        'perPassMs=${sw.elapsedMicroseconds / 10 / 1000} sink=$sink',
      );
    },
  );
}
