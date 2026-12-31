import 'dart:math' as math;
import 'dart:typed_data';

import 'package:forced_alignment/src/constants.dart';

/// Linear-resample mono PCM to [kAlignmentSampleRate] Float32 in `[-1, 1]`.
Float32List resampleToAlignmentRate(Float32List input, int inputRate) {
  if (inputRate <= 0) {
    throw ArgumentError.value(inputRate, 'inputRate');
  }
  if (inputRate == kAlignmentSampleRate) {
    return Float32List.fromList(input);
  }
  if (input.isEmpty) {
    return Float32List(0);
  }
  final outLength = (input.length * kAlignmentSampleRate / inputRate).round();
  if (outLength <= 0) {
    return Float32List(0);
  }
  final out = Float32List(outLength);
  final last = input.length - 1;
  for (var i = 0; i < outLength; i++) {
    final src = i * inputRate / kAlignmentSampleRate;
    final i0 = src.floor().clamp(0, last);
    final i1 = (i0 + 1).clamp(0, last);
    final t = src - i0;
    out[i] = input[i0] * (1 - t) + input[i1] * t;
  }
  return out;
}

/// Convert little-endian int16 samples and linear-resample to [kAlignmentSampleRate].
Float32List int16ToAlignmentFloat32(Int16List samples, int inputRate) {
  if (inputRate <= 0) {
    throw ArgumentError.value(inputRate, 'inputRate');
  }
  if (inputRate == kAlignmentSampleRate) {
    return int16ToFloat32(samples);
  }
  if (samples.isEmpty) {
    return Float32List(0);
  }
  final outLength = (samples.length * kAlignmentSampleRate / inputRate).round();
  if (outLength <= 0) {
    return Float32List(0);
  }
  final out = Float32List(outLength);
  final last = samples.length - 1;
  const invScale = 1.0 / 32768.0;
  final interiorEnd = math.min(
    outLength,
    ((last * kAlignmentSampleRate) / inputRate).floor(),
  );
  for (var i = 0; i < interiorEnd; i++) {
    final src = i * inputRate / kAlignmentSampleRate;
    final i0 = src.floor();
    final t = src - i0;
    final s0 = samples[i0] * invScale;
    final s1 = samples[i0 + 1] * invScale;
    out[i] = s0 * (1 - t) + s1 * t;
  }
  for (var i = interiorEnd; i < outLength; i++) {
    final src = i * inputRate / kAlignmentSampleRate;
    final i0 = src.floor().clamp(0, last);
    final i1 = (i0 + 1).clamp(0, last);
    final t = src - i0;
    final s0 = samples[i0] * invScale;
    final s1 = samples[i1] * invScale;
    out[i] = s0 * (1 - t) + s1 * t;
  }
  return out;
}

/// Convert little-endian int16 samples to Float32 in `[-1, 1]`.
Float32List int16ToFloat32(List<int> samples) {
  final out = Float32List(samples.length);
  for (var i = 0; i < samples.length; i++) {
    out[i] = samples[i] / 32768.0;
  }
  return out;
}
