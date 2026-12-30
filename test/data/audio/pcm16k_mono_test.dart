import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:forced_alignment/forced_alignment.dart';

import 'package:enjoy_player/data/audio/pcm16k_mono.dart';

Uint8List _wavBytes({
  required int audioFormat,
  required int channels,
  required int sampleRate,
  required int bitsPerSample,
  required Uint8List data,
}) {
  final align = channels * (bitsPerSample ~/ 8);
  final bytes = Uint8List(44 + data.length);
  final bd = ByteData.sublistView(bytes);
  void ascii(int o, String s) {
    for (var i = 0; i < s.length; i++) {
      bytes[o + i] = s.codeUnitAt(i);
    }
  }

  ascii(0, 'RIFF');
  bd.setUint32(4, 36 + data.length, Endian.little);
  ascii(8, 'WAVE');
  ascii(12, 'fmt ');
  bd.setUint32(16, 16, Endian.little);
  bd.setUint16(20, audioFormat, Endian.little);
  bd.setUint16(22, channels, Endian.little);
  bd.setUint32(24, sampleRate, Endian.little);
  bd.setUint32(28, sampleRate * align, Endian.little);
  bd.setUint16(32, align, Endian.little);
  bd.setUint16(34, bitsPerSample, Endian.little);
  ascii(36, 'data');
  bd.setUint32(40, data.length, Endian.little);
  bytes.setRange(44, 44 + data.length, data);
  return bytes;
}

Uint8List _pcm16Wav({
  required int sampleRate,
  required int channels,
  required Int16List samples,
}) {
  final data = ByteData(samples.length * 2);
  for (var i = 0; i < samples.length; i++) {
    data.setInt16(i * 2, samples[i], Endian.little);
  }
  return _wavBytes(
    audioFormat: 1,
    channels: channels,
    sampleRate: sampleRate,
    bitsPerSample: 16,
    data: data.buffer.asUint8List(),
  );
}

Uint8List _pcm32Wav({
  required int sampleRate,
  required int channels,
  required Int32List samples,
}) {
  final data = ByteData(samples.length * 4);
  for (var i = 0; i < samples.length; i++) {
    data.setInt32(i * 4, samples[i], Endian.little);
  }
  return _wavBytes(
    audioFormat: 1,
    channels: channels,
    sampleRate: sampleRate,
    bitsPerSample: 32,
    data: data.buffer.asUint8List(),
  );
}

Uint8List _float32Wav({
  required int sampleRate,
  required int channels,
  required Float32List samples,
}) {
  final data = ByteData(samples.length * 4);
  for (var i = 0; i < samples.length; i++) {
    data.setFloat32(i * 4, samples[i], Endian.little);
  }
  return _wavBytes(
    audioFormat: 3,
    channels: channels,
    sampleRate: sampleRate,
    bitsPerSample: 32,
    data: data.buffer.asUint8List(),
  );
}

void main() {
  test('16 kHz mono PCM WAV decodes to non-empty Float32List', () {
    final samples = Int16List(kAlignmentSampleRate);
    for (var i = 0; i < samples.length; i++) {
      samples[i] = (i % 64) * 200;
    }
    final wav = _pcm16Wav(sampleRate: 16000, channels: 1, samples: samples);
    final pcm = decodePcmWavTo16kMono(wav);
    expect(pcm, isNotNull);
    expect(pcm!.length, kAlignmentSampleRate);
    expect(pcm.any((s) => s != 0), isTrue);
  });

  test('8 kHz stereo PCM WAV resamples to 16 kHz mono', () {
    const frames = 800;
    final samples = Int16List(frames * 2);
    for (var i = 0; i < frames; i++) {
      samples[i * 2] = 1000;
      samples[i * 2 + 1] = 3000;
    }
    final wav = _pcm16Wav(sampleRate: 8000, channels: 2, samples: samples);
    final pcm = decodePcmWavTo16kMono(wav);
    expect(pcm, isNotNull);
    expect(pcm!.length, closeTo(1600, 2));
    expect(pcm.first, closeTo((1000 + 3000) / 2 / 32768.0, 0.001));
  });

  test('16 kHz stereo PCM32 WAV averages channels scaled by 2^31', () {
    const frames = 800;
    final samples = Int32List(frames * 2);
    for (var i = 0; i < frames; i++) {
      samples[i * 2] = 1073741824;
      samples[i * 2 + 1] = -2147483648;
    }
    final wav = _pcm32Wav(sampleRate: 16000, channels: 2, samples: samples);
    final pcm = decodePcmWavTo16kMono(wav);
    expect(pcm, isNotNull);
    expect(pcm!.length, frames);
    expect(pcm.first, closeTo(-0.25, 1e-6));
    expect(pcm.any((s) => s != 0), isTrue);
  });

  test('16 kHz stereo float32 WAV averages channels at full scale 1', () {
    const frames = 800;
    final samples = Float32List(frames * 2);
    for (var i = 0; i < frames; i++) {
      samples[i * 2] = 0.5;
      samples[i * 2 + 1] = -0.25;
    }
    final wav = _float32Wav(sampleRate: 16000, channels: 2, samples: samples);
    final pcm = decodePcmWavTo16kMono(wav);
    expect(pcm, isNotNull);
    expect(pcm!.length, frames);
    expect(pcm.first, closeTo(0.125, 1e-6));
    expect(pcm.any((s) => s != 0), isTrue);
  });

  test('unsupported 8-bit PCM WAV returns null in-process', () {
    final wav = _wavBytes(
      audioFormat: 1,
      channels: 1,
      sampleRate: 16000,
      bitsPerSample: 8,
      data: Uint8List.fromList(List.filled(160, 128)),
    );
    expect(decodePcmWavTo16kMono(wav), isNull);
  });

  test('non-WAV bytes return null in-process', () {
    expect(decodePcmWavTo16kMono(Uint8List.fromList([1, 2, 3, 4])), isNull);
  });

  test('decodeToPcm16kMono succeeds for a PCM WAV fixture', () async {
    final samples = Int16List(800);
    final wav = _pcm16Wav(sampleRate: 8000, channels: 1, samples: samples);
    final pcm = await decodeToPcm16kMono(wav);
    expect(pcm, isNotEmpty);
    expect(pcm.length, closeTo(1600, 2));
  });

  test('FFmpegKit is used on Android, iOS, and macOS only', () {
    expect(
      pcm16kUsesFfmpegKit(isAndroid: true, isIOS: false, isMacOS: false),
      isTrue,
    );
    expect(
      pcm16kUsesFfmpegKit(isAndroid: false, isIOS: true, isMacOS: false),
      isTrue,
    );
    expect(
      pcm16kUsesFfmpegKit(isAndroid: false, isIOS: false, isMacOS: true),
      isTrue,
    );
    expect(
      pcm16kUsesFfmpegKit(isAndroid: false, isIOS: false, isMacOS: false),
      isFalse,
    );
  });

  test('pre-cancelled token fails fast across decode entrypoints', () async {
    final token = AlignmentCancelToken()..cancel();
    await expectLater(
      decodeToPcm16kMono(Uint8List.fromList([1, 2, 3, 4]), cancel: token),
      throwsA(isA<Pcm16kDecodeException>()),
    );
    await expectLater(
      decodeFileToPcm16kMono('/nonexistent.wav', cancel: token),
      throwsA(isA<Pcm16kDecodeException>()),
    );
    await expectLater(
      decodeFileWindowToPcm16kMono(
        pathOrUri: '/nonexistent.wav',
        startSeconds: 0,
        durationSeconds: 5,
        cancel: token,
      ),
      throwsA(isA<Pcm16kDecodeException>()),
    );
  });
}
