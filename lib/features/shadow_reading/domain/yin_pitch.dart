/// YIN pitch estimator — frame-hop contour aligned with web Essentia defaults.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'waveform_envelope.dart';

/// One pitch estimate per hop starting at 0.
class YinPitchSeries {
  YinPitchSeries({
    required this.sampleRate,
    required this.frameSize,
    required this.hopSize,
    required this.pitchHz,
    required this.voicedProb,
  });

  final double sampleRate;
  final int frameSize;
  final int hopSize;

  /// Length = number of hop positions covering the buffer.
  final List<double?> pitchHz;

  /// Heuristic voice likelihood `[0,1]` per hop (high when periodic).
  final List<double> voicedProb;
}

/// Runs YIN on overlapping frames (Essentia-like: fixed frame/hop across signal).
YinPitchSeries estimatePitchYin(
  Float32List samples,
  double sampleRate, {
  int frameSize = 4096,
  int hopSize = 128,
  double yinThreshold = 0.15,
  double minHz = 55.0,
  double maxHz = 600.0,
}) {
  if (samples.isEmpty || sampleRate <= 0) {
    return YinPitchSeries(
      sampleRate: sampleRate,
      frameSize: frameSize,
      hopSize: hopSize,
      pitchHz: [],
      voicedProb: [],
    );
  }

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
  if (boundedMax < 2) {
    return YinPitchSeries(
      sampleRate: sampleRate,
      frameSize: frameSize,
      hopSize: hopSize,
      pitchHz: pitches,
      voicedProb: probs,
    );
  }

  final prefixSq = _prefixSquareSums(buf);
  final plan = _YinFftPlan.forSizes(frameLen: frameSize, tauMax: boundedMax);
  final yinScratch = Float64List(boundedMax + 1);
  final voicedProbValue = (1.0 - yinThreshold).clamp(0.0, 1.0);

  for (var fi = 0; fi < nHop; fi++) {
    final start = fi * hopSize;
    if (start + frameSize > buf.length) break;

    final tauEstimate = _yinTauForFrameFast(
      buf,
      start,
      frameSize,
      tauMin,
      boundedMax,
      yinThreshold,
      yinScratch,
      prefixSq,
      plan,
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
  final plan = _YinFftPlan.forSizes(frameLen: frameSize, tauMax: tauMax);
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
  _YinFftPlan? plan,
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

final class _YinFftPlan {
  _YinFftPlan._(this.n)
    : m = n >> 1,
      _re = Float64List(n >> 1),
      _im = Float64List(n >> 1),
      _power = Float64List((n >> 1) + 1),
      _unpackCos = Float64List(n >> 1),
      _unpackSin = Float64List(n >> 1),
      _fftCos = Float64List(n >> 2),
      _fftSin = Float64List(n >> 2),
      _bitRevPairs = _buildBitRevPairs(n >> 1) {
    final twoPiOverN = 2.0 * math.pi / n;
    for (var k = 0; k < m; k++) {
      final angle = twoPiOverN * k;
      _unpackCos[k] = math.cos(angle);
      _unpackSin[k] = math.sin(angle);
    }
    final halfM = m >> 1;
    final twoPiOverM = 2.0 * math.pi / m;
    for (var k = 0; k < halfM; k++) {
      final angle = twoPiOverM * k;
      _fftCos[k] = math.cos(angle);
      _fftSin[k] = -math.sin(angle);
    }
  }

  static _YinFftPlan? forSizes({required int frameLen, required int tauMax}) {
    if (frameLen * tauMax <= 4096) return null;
    final needed = frameLen + tauMax;
    var n = 4;
    while (n < needed) {
      n <<= 1;
    }
    return _YinFftPlan._(n);
  }

  static Int32List _buildBitRevPairs(int m) {
    final bits = m.bitLength - 1;
    final pairs = <int>[];
    for (var i = 0; i < m; i++) {
      var rev = 0;
      var x = i;
      for (var b = 0; b < bits; b++) {
        rev = (rev << 1) | (x & 1);
        x >>= 1;
      }
      if (i < rev) {
        pairs.add(i);
        pairs.add(rev);
      }
    }
    return Int32List.fromList(pairs);
  }

  final int n;
  final int m;
  final Float64List _re;
  final Float64List _im;
  final Float64List _power;
  final Float64List _unpackCos;
  final Float64List _unpackSin;
  final Float64List _fftCos;
  final Float64List _fftSin;
  final Int32List _bitRevPairs;

  void _fftForward() {
    final re = _re;
    final im = _im;
    final pairs = _bitRevPairs;
    for (var p = 0; p < pairs.length; p += 2) {
      final i = pairs[p];
      final j = pairs[p + 1];
      final tr = re[i];
      re[i] = re[j];
      re[j] = tr;
      final ti = im[i];
      im[i] = im[j];
      im[j] = ti;
    }

    final fftCos = _fftCos;
    final fftSin = _fftSin;
    for (var halfSize = 1; halfSize < m; halfSize <<= 1) {
      final step = halfSize << 1;
      final twStep = m ~/ step;
      for (var group = 0; group < m; group += step) {
        for (var j = 0; j < halfSize; j++) {
          final evenIdx = group + j;
          final oddIdx = evenIdx + halfSize;
          final twIdx = j * twStep;
          final wRe = fftCos[twIdx];
          final wIm = fftSin[twIdx];
          final oRe = re[oddIdx];
          final oIm = im[oddIdx];
          final tRe = wRe * oRe - wIm * oIm;
          final tIm = wRe * oIm + wIm * oRe;
          final eRe = re[evenIdx];
          final eIm = im[evenIdx];
          re[evenIdx] = eRe + tRe;
          im[evenIdx] = eIm + tIm;
          re[oddIdx] = eRe - tRe;
          im[oddIdx] = eIm - tIm;
        }
      }
    }
  }

  void differenceFunction({
    required Float32List buf,
    required int offset,
    required int frameLen,
    required int tauMax,
    required Float64List prefixSq,
    required Float64List yin,
  }) {
    final re = _re;
    final im = _im;
    re.fillRange(0, m, 0.0);
    im.fillRange(0, m, 0.0);

    final halfLen = frameLen >> 1;
    for (var k = 0; k < halfLen; k++) {
      final src = offset + (k << 1);
      re[k] = buf[src];
      im[k] = buf[src + 1];
    }
    if (frameLen.isOdd) {
      re[halfLen] = buf[offset + frameLen - 1];
    }

    _fftForward();

    final power = _power;
    final x0 = re[0] + im[0];
    final xm = re[0] - im[0];
    power[0] = x0 * x0;
    power[m] = xm * xm;

    final halfM = m >> 1;
    for (var k = 1; k <= halfM; k++) {
      final mk = m - k;
      final aRe = re[k];
      final aIm = im[k];
      final bRe = re[mk];
      final bIm = -im[mk];
      final zeRe = 0.5 * (aRe + bRe);
      final zeIm = 0.5 * (aIm + bIm);
      final zoRe = 0.5 * (aIm - bIm);
      final zoIm = 0.5 * (bRe - aRe);
      final c = _unpackCos[k];
      final s = _unpackSin[k];
      final wZoRe = c * zoRe + s * zoIm;
      final wZoIm = c * zoIm - s * zoRe;
      final xpRe = zeRe + wZoRe;
      final xpIm = zeIm + wZoIm;
      power[k] = xpRe * xpRe + xpIm * xpIm;
      if (mk != k) {
        final xmRe = zeRe - wZoRe;
        final xmIm = zeIm - wZoIm;
        power[mk] = xmRe * xmRe + xmIm * xmIm;
      }
    }

    for (var k = 0; k < m; k++) {
      final pk = power[k];
      final pmk = power[m - k];
      final diff = pk - pmk;
      final c = _unpackCos[k];
      final s = _unpackSin[k];
      re[k] = 0.5 * (pk + pmk) - 0.5 * s * diff;
      im[k] = -0.5 * c * diff;
    }

    _fftForward();

    final invM = 1.0 / m;
    final endOffset = offset + frameLen;
    final totalEnergy = prefixSq[endOffset];
    final startEnergy = prefixSq[offset];
    final maxPairs = (tauMax >> 1) + 1;
    for (var j = 0; j < maxPairs; j++) {
      final tauEven = j << 1;
      if (tauEven >= 1 && tauEven <= tauMax) {
        final corr = re[j] * invM;
        final e1 = prefixSq[endOffset - tauEven] - startEnergy;
        final e2 = totalEnergy - prefixSq[offset + tauEven];
        final d = e1 + e2 - 2.0 * corr;
        yin[tauEven] = d > 0.0 ? d : 0.0;
      }
      final tauOdd = tauEven + 1;
      if (tauOdd <= tauMax) {
        final corr = -im[j] * invM;
        final e1 = prefixSq[endOffset - tauOdd] - startEnergy;
        final e2 = totalEnergy - prefixSq[offset + tauOdd];
        final d = e1 + e2 - 2.0 * corr;
        yin[tauOdd] = d > 0.0 ? d : 0.0;
      }
    }
  }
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

/// Maps hop-space pitch curve onto envelope time stamps (web `mapPitchToEnvelopeTimes`).
List<double?> pitchAtEnvelopeTimes({
  required List<WaveformPoint> envelope,
  required YinPitchSeries yin,
  double minVoicedProb = 0.35,
}) {
  if (envelope.isEmpty) return [];
  final frames = yin.pitchHz.length;
  if (frames == 0) {
    return envelope.map((_) => null).toList();
  }

  final hopSec = yin.hopSize / yin.sampleRate;
  final out = <double?>[];
  for (final p in envelope) {
    final idx = (p.t / hopSec).round().clamp(0, frames - 1);
    final hz = yin.pitchHz[idx];
    final prob = idx < yin.voicedProb.length ? yin.voicedProb[idx] : 0.0;
    final voiced = hz != null && hz.isFinite && hz > 0 && prob >= minVoicedProb;
    out.add(voiced ? hz : null);
  }
  return out;
}
