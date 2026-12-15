import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:forced_alignment/src/constants.dart';
import 'package:forced_alignment/src/synth/resample.dart';

void main() {
  test('identity resample at 16 kHz', () {
    final input = Float32List.fromList([0, 0.5, -0.5, 1]);
    final out = resampleToAlignmentRate(input, kAlignmentSampleRate);
    expect(out, input);
  });

  test('22050 to 16000 changes length', () {
    final input = Float32List(22050);
    for (var i = 0; i < input.length; i++) {
      input[i] = i / input.length;
    }
    final out = resampleToAlignmentRate(input, 22050);
    expect(out.length, kAlignmentSampleRate);
    expect(out.first, closeTo(0, 0.01));
    expect(out.last, closeTo(1, 0.02));
  });

  test('int16ToAlignmentFloat32 matches two-step conversion bit-exactly', () {
    for (final rate in const [16000, 22050, 44100]) {
      final samples = Int16List(rate ~/ 2);
      for (var i = 0; i < samples.length; i++) {
        samples[i] = ((i * 7919) % 65536) - 32768;
      }
      final expected = resampleToAlignmentRate(int16ToFloat32(samples), rate);
      final fused = int16ToAlignmentFloat32(samples, rate);
      expect(fused.length, expected.length, reason: 'rate=$rate');
      for (var i = 0; i < expected.length; i++) {
        expect(fused[i], expected[i], reason: 'rate=$rate index=$i');
      }
    }
    expect(int16ToAlignmentFloat32(Int16List(0), 22050), isEmpty);
    expect(() => int16ToAlignmentFloat32(Int16List(4), 0), throwsArgumentError);
  });
}
