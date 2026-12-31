import 'dart:math' as math;
import 'dart:typed_data';

import 'package:forced_alignment/src/constants.dart';
import 'package:forced_alignment/src/mfcc/radix2_fft.dart';
import 'package:meta/meta.dart';

int _nextPowerOfTwo(int n) {
  var p = 1;
  while (p < n) {
    p <<= 1;
  }
  return p;
}

/// Echogarden-ish hop/window presets (issue #540 § MFCC).
///
/// [windowLength] comes from [windowSeconds]. [fftSize] is the next power of
/// two so the FFT can run; frames are zero-padded to that length.
final class MfccPreset {
  const MfccPreset({required this.windowSeconds, required this.hopSeconds})
    : assert(windowSeconds > 0, 'windowSeconds must be positive'),
      assert(hopSeconds > 0, 'hopSeconds must be positive');

  final double windowSeconds;
  final double hopSeconds;

  int get windowLength =>
      (windowSeconds * kAlignmentSampleRate).round().clamp(32, 8192);

  int get fftSize => _nextPowerOfTwo(windowLength);

  int get windowStride =>
      (hopSeconds * kAlignmentSampleRate).round().clamp(16, windowLength);
}

/// The one preset: the app hardcodes medium-granularity alignment, so the
/// low/high presets and the `mfccPresetFor` knob were deleted (audit #695).
const MfccPreset kMfccPresetMedium = MfccPreset(
  windowSeconds: 0.025,
  hopSeconds: 0.010,
);

/// MFCC frames in one flat row-major [Float64List] of `frameCount × stride`
/// cells — one typed allocation and no boxed per-coefficient doubles, which
/// the DTW then walks by offset (issue #827 A3).
final class MfccFrames {
  const MfccFrames({
    required this.data,
    required this.stride,
    required this.frameCount,
  });

  /// Flattens boxed `List<List<double>>` frames. Every frame must share the
  /// first frame's length — a shorter tail frame would otherwise write
  /// garbage into its neighbor's row, so it throws [ArgumentError] instead.
  factory MfccFrames.fromBoxed(List<List<double>> frames) {
    final count = frames.length;
    final stride = count == 0 ? 0 : frames.first.length;
    final flat = Float64List(count * stride);
    var offset = 0;
    for (final frame in frames) {
      if (frame.length != stride) {
        throw ArgumentError.value(
          frame.length,
          'frame $offset',
          'expected $stride coefficients per frame',
        );
      }
      flat.setRange(offset, offset + frame.length, frame);
      offset += frame.length;
    }
    return MfccFrames(data: flat, stride: stride, frameCount: count);
  }

  final Float64List data;
  final int stride;
  final int frameCount;

  int offsetOf(int frame) => frame * stride;
}

final class _SparseMelFilterbank {
  _SparseMelFilterbank._({
    required this.starts,
    required this.weightOffsets,
    required this.weightLengths,
    required this.flatWeights,
  });

  factory _SparseMelFilterbank({
    required int sampleRate,
    required int numFilters,
    required int binCount,
  }) {
    final starts = Int32List(numFilters);
    final weightOffsets = Int32List(numFilters);
    final weightLengths = Int32List(numFilters);
    final interval = 1127 * math.log(1 + sampleRate / 700) / (numFilters + 1);
    final gridIndexes = Int32List(numFilters + 2);
    for (var i = 0; i < gridIndexes.length; i++) {
      final mel = i * interval;
      final hertz = 700 * (math.exp(mel / 1127) - 1);
      gridIndexes[i] = (hertz * binCount / sampleRate).floor();
    }
    var totalWeights = 0;
    for (var i = 0; i < numFilters; i++) {
      final leftLength = gridIndexes[i + 1] - gridIndexes[i];
      final rightLength = gridIndexes[i + 2] - gridIndexes[i + 1];
      final supportEnd = math.min(
        gridIndexes[i] + leftLength + 1 + rightLength,
        binCount,
      );
      final weightCount = math.max(0, supportEnd - gridIndexes[i]);
      starts[i] = gridIndexes[i];
      weightOffsets[i] = totalWeights;
      weightLengths[i] = weightCount;
      totalWeights += weightCount;
    }
    final flatWeights = Float64List(totalWeights);
    for (var i = 0; i < numFilters; i++) {
      final leftLength = gridIndexes[i + 1] - gridIndexes[i];
      final rightLength = gridIndexes[i + 2] - gridIndexes[i + 1];
      final weightCount = weightLengths[i];
      final offset = weightOffsets[i];
      for (var v = 0; v < leftLength && v < weightCount; v++) {
        flatWeights[offset + v] = v / leftLength;
      }
      if (leftLength < weightCount) {
        flatWeights[offset + leftLength] = 1.0;
      }
      for (
        var v = 0;
        leftLength + 1 + v < weightCount && v < rightLength;
        v++
      ) {
        flatWeights[offset + leftLength + 1 + v] =
            (rightLength - 1 - v) / rightLength;
      }
    }
    return _SparseMelFilterbank._(
      starts: starts,
      weightOffsets: weightOffsets,
      weightLengths: weightLengths,
      flatWeights: flatWeights,
    );
  }

  final Int32List starts;
  final Int32List weightOffsets;
  final Int32List weightLengths;
  final Float64List flatWeights;
}

final class _MfccImmutableTables {
  _MfccImmutableTables({required this.fftSize, required this.windowLength})
    : binCount = (fftSize ~/ 2) + 1,
      filterbank = _SparseMelFilterbank(
        sampleRate: kAlignmentSampleRate,
        numFilters: kMelFilterCount,
        binCount: (fftSize ~/ 2) + 1,
      ),
      dctCosines = Float64List(
        (kCepstralCoefficientCount - 1) * kMelFilterCount,
      ),
      dctScalingFactor = math.sqrt(1 / (2 * kMelFilterCount)),
      fft = Radix2FftPlan(fftSize) {
    for (var k = 1; k < kCepstralCoefficientCount; k++) {
      for (var n = 0; n < kMelFilterCount; n++) {
        dctCosines[(k - 1) * kMelFilterCount + n] = math.cos(
          math.pi * k * (2 * n + 1) / (2 * kMelFilterCount),
        );
      }
    }
  }

  final int fftSize;
  final int windowLength;
  final int binCount;
  final _SparseMelFilterbank filterbank;
  final Float64List dctCosines;
  final double dctScalingFactor;
  final Radix2FftPlan fft;
}

/// Caller-owned mutable scratch buffers for [extractMfccFrames].
///
/// Kept separate from cached immutable FFT/mel tables so extraction is
/// reentrant across overlapping or nested invocations.
final class MfccScratch {
  MfccScratch(int fftSize)
    : frame = Float64List(fftSize),
      imag = Float64List(fftSize),
      spectrum = Float64List((fftSize ~/ 2) + 1),
      mel = Float64List(kMelFilterCount);

  final Float64List frame;
  final Float64List imag;
  final Float64List spectrum;
  final Float64List mel;
}

final Map<(int, int), _MfccImmutableTables> _mfccTablesCache = {};
int _debugMfccTableBuildCount = 0;

@visibleForTesting
int get debugMfccTableBuildCount => _debugMfccTableBuildCount;

@visibleForTesting
void debugResetMfccTableCache() {
  _mfccTablesCache.clear();
  _debugMfccTableBuildCount = 0;
}

_MfccImmutableTables _getMfccTables(int fftSize, int windowLength) {
  return _mfccTablesCache.putIfAbsent((fftSize, windowLength), () {
    _debugMfccTableBuildCount++;
    return _MfccImmutableTables(fftSize: fftSize, windowLength: windowLength);
  });
}

const int kMelFilterCount = 26;
const int kCepstralCoefficientCount = 13;
const double kPreEmphasisFactor = 0.97;

double _safeLog(double value) =>
    value <= 0 ? math.log(double.minPositive) : math.log(value);

/// MFCC frames for 16 kHz mono PCM. Pads short signals to one window.
///
/// Pass a caller-owned [scratch] buffer to reuse allocations within one job;
/// omit it for standalone reentrant calls.
MfccFrames extractMfccFrames(
  Float32List signal,
  MfccPreset preset, {
  MfccScratch? scratch,
}) {
  const numCoefs = kCepstralCoefficientCount;
  final window = preset.windowLength;
  final fftSize = preset.fftSize;
  final tables = _getMfccTables(fftSize, window);
  final activeScratch = scratch != null && scratch.frame.length == fftSize
      ? scratch
      : MfccScratch(fftSize);
  Float32List samples;
  if (signal.length < window) {
    samples = Float32List(window);
    samples.setRange(0, signal.length, signal);
  } else {
    samples = signal;
  }
  final stride = preset.windowStride;
  final rawCount = ((samples.length - window) ~/ stride) + 1;
  final frameCount = rawCount < 1 ? 1 : rawCount;
  final flat = Float64List(frameCount * numCoefs);
  final frame = activeScratch.frame;
  final imag = activeScratch.imag;
  final spectrum = activeScratch.spectrum;
  final mel = activeScratch.mel;
  final dctScalingFactor = tables.dctScalingFactor;
  final filterbank = tables.filterbank;
  final filterStarts = filterbank.starts;
  final filterOffsets = filterbank.weightOffsets;
  final filterLengths = filterbank.weightLengths;
  final flatWeights = filterbank.flatWeights;
  final dctCosines = tables.dctCosines;
  final binCount = tables.binCount;
  final invFftSize = 1.0 / fftSize;
  final dctGain = 2 * dctScalingFactor;
  var outOffset = 0;
  for (var i = 0; i + window <= samples.length; i += stride) {
    var previous = 0.0;
    for (var j = 0; j < window; j++) {
      final original = samples[i + j];
      frame[j] = original - previous * kPreEmphasisFactor;
      previous = original;
    }
    if (window < fftSize) {
      frame[window] = 0.0 - previous * kPreEmphasisFactor;
      if (window + 1 < fftSize) {
        frame.fillRange(window + 1, fftSize, 0.0);
      }
    }
    imag.fillRange(0, fftSize, 0.0);
    tables.fft.transform(frame, imag);
    var energy = 0.0;
    for (var j = 0; j < binCount; j++) {
      final re = frame[j];
      final im = imag[j];
      final power = (re * re + im * im) * invFftSize;
      spectrum[j] = power;
      energy += power;
    }
    for (var f = 0; f < kMelFilterCount; f++) {
      final start = filterStarts[f];
      final wOffset = filterOffsets[f];
      final wLen = filterLengths[f];
      var sum = 0.0;
      for (var j = 0; j < wLen; j++) {
        sum += spectrum[start + j] * flatWeights[wOffset + j];
      }
      mel[f] = _safeLog(sum);
    }
    flat[outOffset] = _safeLog(energy);
    for (var k = 1; k < numCoefs; k++) {
      var sum = 0.0;
      final row = (k - 1) * kMelFilterCount;
      for (var n = 0; n < kMelFilterCount; n++) {
        sum += mel[n] * dctCosines[row + n];
      }
      flat[outOffset + k] = sum * dctGain;
    }
    outOffset += numCoefs;
  }
  return MfccFrames(data: flat, stride: numCoefs, frameCount: frameCount);
}
