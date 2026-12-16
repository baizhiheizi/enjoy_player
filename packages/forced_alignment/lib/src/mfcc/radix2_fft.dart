import 'dart:math' as math;
import 'dart:typed_data';

/// Iterative radix-2 FFT over paired [Float64List] real/imaginary buffers.
///
/// The plan owns the twiddle table for one [size]; [transform] runs in place
/// with no per-call allocations.
final class Radix2FftPlan {
  Radix2FftPlan(this.size)
    : _twiddleCos = Float64List(size),
      _twiddleSin = Float64List(size),
      _bitRevSwapPairs = _buildBitRevSwapPairs(size) {
    final turn = 2 * math.pi / size;
    for (var n = 0; n < size; n++) {
      final argument = (-n * turn) % (2 * math.pi);
      _twiddleCos[n] = math.cos(argument);
      _twiddleSin[n] = math.sin(argument);
    }
  }

  static Int32List _buildBitRevSwapPairs(int size) {
    final pairs = <int>[];
    var j = 0;
    for (var i = 1; i < size; i++) {
      var bit = size >> 1;
      for (; j & bit != 0; bit >>= 1) {
        j ^= bit;
      }
      j ^= bit;
      if (i < j) {
        pairs
          ..add(i)
          ..add(j);
      }
    }
    return Int32List.fromList(pairs);
  }

  final int size;
  final Float64List _twiddleCos;
  final Float64List _twiddleSin;
  final Int32List _bitRevSwapPairs;

  void transform(Float64List real, Float64List imag) {
    final size = this.size;
    final swapPairs = _bitRevSwapPairs;
    final swapLen = swapPairs.length;
    for (var p = 0; p < swapLen; p += 2) {
      final i = swapPairs[p];
      final j = swapPairs[p + 1];
      final swappedReal = real[i];
      real[i] = real[j];
      real[j] = swappedReal;
      final swappedImag = imag[i];
      imag[i] = imag[j];
      imag[j] = swappedImag;
    }
    if (size >= 2) {
      for (var base = 0; base < size; base += 2) {
        final ar = real[base];
        final ai = imag[base];
        final xr = real[base + 1];
        final xi = imag[base + 1];
        real[base] = ar + xr;
        imag[base] = ai + xi;
        real[base + 1] = ar - xr;
        imag[base + 1] = ai - xi;
      }
    }
    final twiddleCos = _twiddleCos;
    final twiddleSin = _twiddleSin;
    for (var length = 4; length <= size; length <<= 1) {
      final half = length >> 1;
      final twiddleStride = size ~/ length;
      for (var base = 0; base < size; base += length) {
        for (var k = 0; k < half; k++) {
          final n = k * twiddleStride;
          final wr = twiddleCos[n];
          final wi = twiddleSin[n];
          final idx1 = base + k;
          final idx2 = idx1 + half;
          final xr = real[idx2];
          final xi = imag[idx2];
          final tr = xr * wr - xi * wi;
          final ti = xr * wi + xi * wr;
          final ar = real[idx1];
          final ai = imag[idx1];
          real[idx1] = ar + tr;
          imag[idx1] = ai + ti;
          real[idx2] = ar - tr;
          imag[idx2] = ai - ti;
        }
      }
    }
  }
}
