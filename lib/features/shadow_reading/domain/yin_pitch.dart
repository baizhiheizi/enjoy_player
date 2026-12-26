/// YIN pitch estimator evaluated at waveform envelope timestamps.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:enjoy_player/features/shadow_reading/domain/waveform_envelope.dart';
import 'package:enjoy_player/features/shadow_reading/domain/yin_fft_plan.dart';

/// Evaluates speech YIN F0 only at [envelope] timestamps, decimating high-rate
/// PCM (~44.1 kHz) toward ~16 kHz and reusing a single scratch buffer.
List<double?> estimatePitchAtEnvelopeTimes({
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
    if (outLen <= 0) {
      return List<double?>.filled(envelope.length, null);
    }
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

  final prefixSq = _prefixSquareSums(buf);
  final plan = YinFftPlan.forSizes(frameLen: frameSize, tauMax: tauMax);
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
    final tauEstimate = _yinTauForFrameFast(
      buf,
      start,
      frameSize,
      tauMin,
      tauMax,
      yinThreshold,
      yinScratch,
      prefixSq,
      plan,
    );
    final double? hz = (tauEstimate != null && tauEstimate > 1)
        ? workRate / tauEstimate
        : null;
    lastHz = (hz != null && hz.isFinite && hz > 0) ? hz : null;
    out[i] = lastHz;
  }
  return out;
}

Float64List _prefixSquareSums(Float32List buf) {
  final out = Float64List(buf.length + 1);
  var acc = 0.0;
  for (var i = 0; i < buf.length; i++) {
    final v = buf[i];
    acc += v * v;
    out[i + 1] = acc;
  }
  return out;
}

double? _yinTauForFrameFast(
  Float32List buf,
  int offset,
  int frameLen,
  int tauMin,
  int tauMax,
  double threshold,
  Float64List yin,
  Float64List prefixSq,
  YinFftPlan? plan,
) {
  if (tauMax < 2) return null;
  if (prefixSq[offset + frameLen] - prefixSq[offset] <= 0.0) return null;

  if (plan == null) {
    return _yinTauForFrame(
      buf,
      offset,
      frameLen,
      tauMin,
      tauMax,
      threshold,
      yin,
    );
  }

  plan.differenceFunction(
    buf: buf,
    offset: offset,
    frameLen: frameLen,
    tauMax: tauMax,
    prefixSq: prefixSq,
    yin: yin,
  );

  return _yinPickTau(yin, tauMin, tauMax, threshold);
}

double? _yinTauForFrame(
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

  return _yinPickTau(yin, tauMin, tauMax, threshold);
}

double? _yinPickTau(Float64List yin, int tauMin, int tauMax, double threshold) {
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
      return _parabolicMin(yin, tau);
    }
    tau++;
  }
  return null;
}

double _parabolicMin(List<double> yin, int tau) {
  if (tau <= 0 || tau >= yin.length - 1) return tau.toDouble();
  final s0 = yin[tau - 1];
  final s1 = yin[tau];
  final s2 = yin[tau + 1];
  final denom = s0 - 2 * s1 + s2;
  if (denom.abs() < 1e-12) return tau.toDouble();
  final x = tau + (s0 - s2) / (2 * denom);
  return x.clamp(1.0, yin.length - 2.0);
}
