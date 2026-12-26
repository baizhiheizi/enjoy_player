import 'dart:math' as math;
import 'dart:typed_data';

import 'package:enjoy_player/features/shadow_reading/domain/waveform_envelope.dart';
import 'package:enjoy_player/features/shadow_reading/domain/yin_fft_plan.dart';
import 'package:enjoy_player/features/shadow_reading/domain/yin_pitch.dart';
import 'package:flutter_test/flutter_test.dart';

Float32List _sineWave({
  required double sampleRate,
  required double freq,
  required int length,
}) {
  final samples = Float32List(length);
  for (var i = 0; i < length; i++) {
    samples[i] = math.sin(2 * math.pi * freq * i / sampleRate);
  }
  return samples;
}

void main() {
  group('estimatePitchAtEnvelopeTimes', () {
    test('returns empty list for empty envelope', () {
      final samples = _sineWave(sampleRate: 44100, freq: 220, length: 4096);
      final result = estimatePitchAtEnvelopeTimes(
        samples: samples,
        sampleRate: 44100,
        envelope: const [],
      );
      expect(result, isEmpty);
    });

    test('returns all nulls for empty samples', () {
      const envelope = [
        WaveformPoint(t: 0.0, amp: 0.5),
        WaveformPoint(t: 0.1, amp: 0.5),
      ];
      final result = estimatePitchAtEnvelopeTimes(
        samples: Float32List(0),
        sampleRate: 44100,
        envelope: envelope,
      );
      expect(result, [null, null]);
    });

    test('returns all nulls for non-positive sample rate', () {
      final samples = Float32List.fromList([0.1, 0.2, -0.1]);
      const envelope = [WaveformPoint(t: 0.0, amp: 0.5)];
      expect(
        estimatePitchAtEnvelopeTimes(
          samples: samples,
          sampleRate: 0,
          envelope: envelope,
        ),
        [null],
      );
      expect(
        estimatePitchAtEnvelopeTimes(
          samples: samples,
          sampleRate: -1,
          envelope: envelope,
        ),
        [null],
      );
    });

    test('returns all nulls when buffer is shorter than decimation factor', () {
      final samples = Float32List.fromList([0.1, 0.2]);
      const envelope = [WaveformPoint(t: 0.0, amp: 0.5)];
      final result = estimatePitchAtEnvelopeTimes(
        samples: samples,
        sampleRate: 44100,
        envelope: envelope,
      );
      expect(result, [null]);
    });

    test(
      'returns all nulls when heuristic voiced prob is below minVoicedProb',
      () {
        final samples = _sineWave(sampleRate: 16000, freq: 220, length: 8000);
        const envelope = [
          WaveformPoint(t: 0.0, amp: 0.8),
          WaveformPoint(t: 0.2, amp: 0.8),
        ];
        final result = estimatePitchAtEnvelopeTimes(
          samples: samples,
          sampleRate: 16000,
          envelope: envelope,
          yinThreshold: 0.7,
          minVoicedProb: 0.35,
        );
        expect(result, [null, null]);
      },
    );

    test('yinThreshold of 0 rejects all frames', () {
      const sampleRate = 44100.0;
      final samples = _sineWave(
        sampleRate: sampleRate,
        freq: 440,
        length: sampleRate.toInt(),
      );
      final envelope = List<WaveformPoint>.generate(
        10,
        (i) => WaveformPoint(t: i * 0.05, amp: 0.8),
      );
      final result = estimatePitchAtEnvelopeTimes(
        samples: samples,
        sampleRate: sampleRate,
        envelope: envelope,
        yinThreshold: 0.0,
      );
      expect(result, everyElement(isNull));
    });

    test('pads short buffers to frameSize and computes pitch', () {
      const sampleRate = 16000.0;
      const freq = 440.0;
      final samples = _sineWave(
        sampleRate: sampleRate,
        freq: freq,
        length: 1000,
      );
      const envelope = [
        WaveformPoint(t: 0.0, amp: 0.8),
        WaveformPoint(t: 0.03, amp: 0.8),
      ];
      final result = estimatePitchAtEnvelopeTimes(
        samples: samples,
        sampleRate: sampleRate,
        envelope: envelope,
      );
      expect(result, hasLength(2));
      expect(result.first, isNotNull);
      expect(result.first!, closeTo(freq, freq * 0.05));
    });

    test('clamps out-of-range envelope timestamps to valid frame bounds', () {
      const sampleRate = 16000.0;
      const freq = 220.0;
      final samples = _sineWave(
        sampleRate: sampleRate,
        freq: freq,
        length: 4000,
      );
      const envelope = [
        WaveformPoint(t: -1.0, amp: 0.5),
        WaveformPoint(t: 0.0, amp: 0.5),
        WaveformPoint(t: 100.0, amp: 0.8),
      ];
      final result = estimatePitchAtEnvelopeTimes(
        samples: samples,
        sampleRate: sampleRate,
        envelope: envelope,
      );
      expect(result, hasLength(3));
      expect(result[0], result[1]);
      for (final hz in result) {
        expect(hz, isNotNull);
        expect(hz!, closeTo(freq, freq * 0.05));
      }
    });

    test('accurately tracks 220 Hz sine at 44.1 kHz without full hop grid', () {
      const sampleRate = 44100.0;
      const freq = 220.0;
      final samples = _sineWave(
        sampleRate: sampleRate,
        freq: freq,
        length: sampleRate.toInt(),
      );
      final envelope = List<WaveformPoint>.generate(
        20,
        (i) => WaveformPoint(t: i * 0.04, amp: 0.8),
      );
      final hzList = estimatePitchAtEnvelopeTimes(
        samples: samples,
        sampleRate: sampleRate,
        envelope: envelope,
      );
      expect(hzList, hasLength(envelope.length));
      final voiced = hzList.whereType<double>().toList();
      expect(voiced, isNotEmpty);
      for (final hz in voiced) {
        expect(hz, closeTo(freq, freq * 0.05));
      }
    });

    test('accurately tracks 440 Hz sine at 16 kHz without decimation', () {
      const sampleRate = 16000.0;
      const freq = 440.0;
      final samples = _sineWave(
        sampleRate: sampleRate,
        freq: freq,
        length: sampleRate.toInt(),
      );
      final envelope = List<WaveformPoint>.generate(
        16,
        (i) => WaveformPoint(t: i * 0.05, amp: 0.8),
      );
      final hzList = estimatePitchAtEnvelopeTimes(
        samples: samples,
        sampleRate: sampleRate,
        envelope: envelope,
      );
      expect(hzList, hasLength(envelope.length));
      final voiced = hzList.whereType<double>().toList();
      expect(voiced, isNotEmpty);
      for (final hz in voiced) {
        expect(hz, closeTo(freq, freq * 0.05));
      }
    });
  });

  group('YinFftPlan', () {
    test('returns null for small frame/tau products', () {
      expect(YinFftPlan.forSizes(frameLen: 64, tauMax: 32), isNull);
    });

    test('allocates power-of-two plan covering frameLen + tauMax', () {
      final plan = YinFftPlan.forSizes(frameLen: 1367, tauMax: 270);
      expect(plan, isNotNull);
      expect(plan!.n, 2048);
      expect(plan.m, 1024);
    });
  });
}
