import 'dart:math' as math;
import 'dart:typed_data';

import 'package:enjoy_player/features/shadow_reading/domain/waveform_envelope.dart';
import 'package:enjoy_player/features/shadow_reading/domain/yin_pitch.dart';
import 'package:flutter_test/flutter_test.dart';

double? _legacyYinTauForFrame(
  Float32List buf,
  int offset,
  int frameLen,
  int tauMin,
  int tauMax,
  double threshold,
  Float64List yin,
) {
  if (tauMax < 2) return null;
  for (var tau = 1; tau <= tauMax; tau++) {
    var s = 0.0;
    final limit = frameLen - tau;
    for (var i = 0; i < limit; i++) {
      final delta = buf[offset + i] - buf[offset + i + tau];
      s += delta * delta;
    }
    yin[tau] = s;
  }
  yin[0] = 1;
  var running = 0.0;
  for (var tau = 1; tau <= tauMax; tau++) {
    running += yin[tau];
    if (running == 0) {
      yin[tau] = 1;
    } else {
      yin[tau] *= tau / running;
    }
  }
  var tau = math.max(2, tauMin);
  while (tau < tauMax) {
    if (yin[tau] < threshold) {
      while (tau + 1 < tauMax && yin[tau + 1] < yin[tau]) {
        tau++;
      }
      if (tau <= 0 || tau >= yin.length - 1) return tau.toDouble();
      final s0 = yin[tau - 1];
      final s1 = yin[tau];
      final s2 = yin[tau + 1];
      final denom = s0 - 2 * s1 + s2;
      if (denom.abs() < 1e-12) return tau.toDouble();
      return (tau + (s0 - s2) / (2 * denom)).clamp(1.0, yin.length - 2.0);
    }
    tau++;
  }
  return null;
}

List<double?> _legacyEstimatePitchAtEnvelopeTimes({
  required Float32List samples,
  required double sampleRate,
  required List<WaveformPoint> envelope,
  double yinThreshold = 0.15,
  double minVoicedProb = 0.35,
  double minHz = 55.0,
  double maxHz = 600.0,
}) {
  if (envelope.isEmpty) return const [];
  if (samples.isEmpty || sampleRate <= 0) {
    return List<double?>.filled(envelope.length, null);
  }
  final prob = (1.0 - yinThreshold).clamp(0.0, 1.0);
  if (prob < minVoicedProb) {
    return List<double?>.filled(envelope.length, null);
  }
  final decimation = sampleRate >= 28000 ? (sampleRate / 14700).floor() : 1;
  final Float32List workSamples;
  final double workRate;
  if (decimation > 1) {
    final outLen = samples.length ~/ decimation;
    if (outLen <= 0) return List<double?>.filled(envelope.length, null);
    final decimated = Float32List(outLen);
    final inv = 1.0 / decimation;
    for (var i = 0; i < outLen; i++) {
      final base = i * decimation;
      var sum = 0.0;
      for (var k = 0; k < decimation; k++) {
        sum += samples[base + k];
      }
      decimated[i] = sum * inv;
    }
    workSamples = decimated;
    workRate = sampleRate / decimation;
  } else {
    workSamples = samples;
    workRate = sampleRate;
  }
  final frameSize = (0.093 * workRate).round().clamp(512, 4096);
  final buf = workSamples.length < frameSize
      ? (Float32List(frameSize)..setRange(0, workSamples.length, workSamples))
      : workSamples;
  final maxStart = buf.length - frameSize;
  final half = frameSize ~/ 2;
  final tauMax = math.min(half - 1, (workRate / minHz).ceil() + 2);
  final tauMin = math.max(2, (workRate / maxHz).floor());
  if (tauMax < 2 || maxStart < 0) {
    return List<double?>.filled(envelope.length, null);
  }
  final yinScratch = Float64List(tauMax + 1);
  final out = List<double?>.filled(envelope.length, null);
  var lastStart = -1;
  double? lastHz;
  for (var i = 0; i < envelope.length; i++) {
    final start = (envelope[i].t * workRate).round().clamp(0, maxStart);
    if (start == lastStart) {
      out[i] = lastHz;
      continue;
    }
    lastStart = start;
    final tauEstimate = _legacyYinTauForFrame(
      buf,
      start,
      frameSize,
      tauMin,
      tauMax,
      yinThreshold,
      yinScratch,
    );
    final double? hz = (tauEstimate != null && tauEstimate > 1)
        ? workRate / tauEstimate
        : null;
    lastHz = (hz != null && hz.isFinite && hz > 0) ? hz : null;
    out[i] = lastHz;
  }
  return out;
}

YinPitchSeries _legacyEstimatePitchYin(
  Float32List samples,
  double sampleRate, {
  int frameSize = 4096,
  int hopSize = 128,
  double yinThreshold = 0.15,
  double minHz = 55.0,
  double maxHz = 600.0,
}) {
  final padded = samples.length < frameSize ? Float32List(frameSize) : samples;
  if (samples.length < frameSize) {
    padded.setRange(0, samples.length, samples);
  }
  final buf = padded;
  final nHop = 1 + ((buf.length - frameSize) / hopSize).floor();
  final pitches = List<double?>.filled(nHop, null);
  final probs = List<double>.filled(nHop, 0);
  final half = frameSize ~/ 2;
  final maxPossibleTau = half - 1;
  final boundedMax = minHz > 0
      ? math.min(maxPossibleTau, (sampleRate / minHz).ceil() + 2)
      : maxPossibleTau;
  final tauMin = maxHz > 0 ? math.max(2, (sampleRate / maxHz).floor()) : 2;
  final yinScratch = Float64List(boundedMax + 1);
  final voicedProbValue = (1.0 - yinThreshold).clamp(0.0, 1.0);
  for (var fi = 0; fi < nHop; fi++) {
    final start = fi * hopSize;
    if (start + frameSize > buf.length) break;
    final tauEstimate = _legacyYinTauForFrame(
      buf,
      start,
      frameSize,
      tauMin,
      boundedMax,
      yinThreshold,
      yinScratch,
    );
    if (tauEstimate != null && tauEstimate > 1) {
      pitches[fi] = sampleRate / tauEstimate;
      probs[fi] = voicedProbValue;
    }
  }
  return YinPitchSeries(
    sampleRate: sampleRate,
    frameSize: frameSize,
    hopSize: hopSize,
    pitchHz: pitches,
    voicedProb: probs,
  );
}

Float32List _syntheticSpeechClip({
  required double sampleRate,
  required double durationSec,
  int seed = 17,
}) {
  final rng = math.Random(seed);
  final count = (sampleRate * durationSec).round();
  final samples = Float32List(count);
  var phase = 0.0;
  for (var i = 0; i < count; i++) {
    final t = i / sampleRate;
    final segment = (t * 2.0).floor() % 4;
    if (segment == 2) {
      samples[i] = 0.0;
      continue;
    }
    if (segment == 3) {
      samples[i] = (rng.nextDouble() * 2.0 - 1.0) * 0.15;
      continue;
    }
    final f0 = 135.0 + 35.0 * math.sin(2 * math.pi * 1.3 * t);
    phase += 2 * math.pi * f0 / sampleRate;
    final voiced =
        0.55 * math.sin(phase) +
        0.28 * math.sin(2 * phase + 0.3) +
        0.14 * math.sin(3 * phase + 0.7) +
        0.03 * (rng.nextDouble() * 2.0 - 1.0);
    samples[i] = voiced;
  }
  return samples;
}

void main() {
  group('yin_pitch FFT parity', () {
    test(
      'estimatePitchAtEnvelopeTimes matches legacy naive YIN on speech-like corpus',
      () {
        const sampleRate = 44100.0;
        final samples = _syntheticSpeechClip(
          sampleRate: sampleRate,
          durationSec: 3.0,
        );
        final envelope = computePeakEnvelope(samples, sampleRate, points: 520);

        final fast = estimatePitchAtEnvelopeTimes(
          samples: samples,
          sampleRate: sampleRate,
          envelope: envelope,
        );
        final legacy = _legacyEstimatePitchAtEnvelopeTimes(
          samples: samples,
          sampleRate: sampleRate,
          envelope: envelope,
        );

        expect(fast.length, legacy.length);
        for (var i = 0; i < fast.length; i++) {
          final a = fast[i];
          final b = legacy[i];
          if (a == null || b == null) {
            expect(a, b, reason: 'mismatch at index $i');
          } else {
            expect(a, closeTo(b, 1e-4), reason: 'pitch drift at index $i');
          }
        }
      },
    );

    test(
      'estimatePitchYin matches legacy naive YIN on 4096-sample frames and odd sizes',
      () {
        const sampleRate = 16000.0;
        final samples = _syntheticSpeechClip(
          sampleRate: sampleRate,
          durationSec: 1.5,
          seed: 99,
        );

        final fastDefault = estimatePitchYin(samples, sampleRate, hopSize: 512);
        final legacyDefault = _legacyEstimatePitchYin(
          samples,
          sampleRate,
          hopSize: 512,
        );
        expect(fastDefault.pitchHz.length, legacyDefault.pitchHz.length);
        for (var i = 0; i < fastDefault.pitchHz.length; i++) {
          final a = fastDefault.pitchHz[i];
          final b = legacyDefault.pitchHz[i];
          if (a == null || b == null) {
            expect(a, b, reason: 'default hop $i');
          } else {
            expect(a, closeTo(b, 1e-4), reason: 'default hop $i');
          }
          expect(fastDefault.voicedProb[i], legacyDefault.voicedProb[i]);
        }

        final fastOdd = estimatePitchYin(
          samples,
          sampleRate,
          frameSize: 1367,
          hopSize: 683,
        );
        final legacyOdd = _legacyEstimatePitchYin(
          samples,
          sampleRate,
          frameSize: 1367,
          hopSize: 683,
        );
        expect(fastOdd.pitchHz.length, legacyOdd.pitchHz.length);
        for (var i = 0; i < fastOdd.pitchHz.length; i++) {
          final a = fastOdd.pitchHz[i];
          final b = legacyOdd.pitchHz[i];
          if (a == null || b == null) {
            expect(a, b, reason: 'odd hop $i');
          } else {
            expect(a, closeTo(b, 1e-4), reason: 'odd hop $i');
          }
        }
      },
    );

    test('digital silence returns all nulls without NaN', () {
      final silence = Float32List(44100);
      final envelope = List<WaveformPoint>.generate(
        64,
        (i) => WaveformPoint(t: i * 0.015, amp: 0),
      );
      final hz = estimatePitchAtEnvelopeTimes(
        samples: silence,
        sampleRate: 44100.0,
        envelope: envelope,
      );
      expect(hz, everyElement(isNull));
    });
  });

  test(
    'bench (local only): YIN pitch at 520 envelope times (5s 44.1kHz clip)',
    () {
      const sampleRate = 44100.0;
      final samples = _syntheticSpeechClip(
        sampleRate: sampleRate,
        durationSec: 5.0,
      );
      final envelope = computePeakEnvelope(samples, sampleRate, points: 520);

      _legacyEstimatePitchAtEnvelopeTimes(
        samples: samples,
        sampleRate: sampleRate,
        envelope: envelope,
      );
      estimatePitchAtEnvelopeTimes(
        samples: samples,
        sampleRate: sampleRate,
        envelope: envelope,
      );

      const rounds = 3;
      final legacyTimes = <double>[];
      final fastTimes = <double>[];
      var legacySink = 0.0;
      var fastSink = 0.0;

      for (var r = 0; r < rounds; r++) {
        final swLegacy = Stopwatch()..start();
        final outLegacy = _legacyEstimatePitchAtEnvelopeTimes(
          samples: samples,
          sampleRate: sampleRate,
          envelope: envelope,
        );
        swLegacy.stop();
        legacyTimes.add(swLegacy.elapsedMicroseconds / 1000.0);
        for (final v in outLegacy) {
          if (v != null) legacySink += v;
        }

        final swFast = Stopwatch()..start();
        final outFast = estimatePitchAtEnvelopeTimes(
          samples: samples,
          sampleRate: sampleRate,
          envelope: envelope,
        );
        swFast.stop();
        fastTimes.add(swFast.elapsedMicroseconds / 1000.0);
        for (final v in outFast) {
          if (v != null) fastSink += v;
        }
      }

      // ignore: avoid_print
      print(
        'yin envelope (5s 44.1kHz, 520 pts): '
        'legacy=${legacyTimes.map((t) => t.toStringAsFixed(2)).join("/")} ms '
        'fft=${fastTimes.map((t) => t.toStringAsFixed(2)).join("/")} ms '
        '(sinks=${legacySink.toStringAsFixed(1)}/${fastSink.toStringAsFixed(1)})',
      );
      expect(fastSink, closeTo(legacySink, 1.0));
      expect(fastTimes.last, lessThan(200.0));
    },
    skip: 'Local-only microbenchmark; run with --run-skipped.',
  );
}
