/// Reusable radix-2 real-FFT plan for YIN squared-difference curves.
library;

import 'dart:math' as math;
import 'dart:typed_data';

final class YinFftPlan {
  YinFftPlan._(this.n)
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

  /// Allocates a plan sized for [frameLen] and [tauMax], or `null` when
  /// direct evaluation is cheaper.
  static YinFftPlan? forSizes({required int frameLen, required int tauMax}) {
    if (frameLen * tauMax <= 4096) return null;
    final needed = frameLen + tauMax;
    var n = 4;
    while (n < needed) {
      n <<= 1;
    }
    return YinFftPlan._(n);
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

  /// Writes the YIN difference function `d(tau)` for `1 <= tau <= tauMax` into
  /// [yin].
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
