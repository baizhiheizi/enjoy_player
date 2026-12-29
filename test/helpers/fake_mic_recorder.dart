import 'dart:async';
import 'dart:typed_data';

import 'package:record/record.dart';

import 'package:enjoy_player/core/audio/mic_recorder.dart';

/// Minimal RIFF PCM16 mono WAV (44-byte header + samples).
Uint8List buildPcm16Wav(List<int> samples, {int sampleRate = 16000}) {
  const bitsPerSample = 16;
  const numChannels = 1;
  const blockAlign = numChannels * bitsPerSample ~/ 8;
  final byteRate = sampleRate * blockAlign;
  final dataSize = samples.length * blockAlign;
  final data = ByteData(44 + dataSize);
  void ascii(int offset, String s) {
    for (var i = 0; i < s.length; i++) {
      data.setUint8(offset + i, s.codeUnitAt(i));
    }
  }

  ascii(0, 'RIFF');
  data.setUint32(4, 36 + dataSize, Endian.little);
  ascii(8, 'WAVE');
  ascii(12, 'fmt ');
  data.setUint32(16, 16, Endian.little);
  data.setUint16(20, 1, Endian.little);
  data.setUint16(22, numChannels, Endian.little);
  data.setUint32(24, sampleRate, Endian.little);
  data.setUint32(28, byteRate, Endian.little);
  data.setUint16(32, blockAlign, Endian.little);
  data.setUint16(34, bitsPerSample, Endian.little);
  ascii(36, 'data');
  data.setUint32(40, dataSize, Endian.little);
  for (var i = 0; i < samples.length; i++) {
    data.setInt16(44 + i * 2, samples[i], Endian.little);
  }
  return data.buffer.asUint8List();
}

class FakeMicRecorder implements MicRecorder {
  bool permissionGranted = true;
  Object? permissionError;
  Object? startError;
  Object? stopError;
  Object? pauseError;
  Object? resumeError;
  String? Function()? stopResult;

  final startedPaths = <String>[];
  RecordConfig? lastConfig;
  int stopCalls = 0;
  int pauseCalls = 0;
  int resumeCalls = 0;
  bool isPaused = false;
  int disposeCalls = 0;

  @override
  Future<bool> hasPermission() async {
    final e = permissionError;
    if (e != null) throw e;
    return permissionGranted;
  }

  @override
  Future<void> start(RecordConfig config, {required String path}) async {
    final e = startError;
    if (e != null) throw e;
    isPaused = false;
    lastConfig = config;
    startedPaths.add(path);
  }

  @override
  Future<String?> stop() async {
    stopCalls++;
    isPaused = false;
    final e = stopError;
    if (e != null) throw e;
    final r = stopResult;
    return r == null ? null : r();
  }

  @override
  Future<void> pause() async {
    pauseCalls++;
    final e = pauseError;
    if (e != null) throw e;
    isPaused = true;
  }

  @override
  Future<void> resume() async {
    resumeCalls++;
    final e = resumeError;
    if (e != null) throw e;
    isPaused = false;
  }

  @override
  Stream<Amplitude> onAmplitudeChanged([Duration? interval]) =>
      const Stream<Amplitude>.empty();

  @override
  Future<void> dispose() async {
    disposeCalls++;
  }
}

/// Recorder whose [start] blocks until [startGate] completes, for tests
/// that need a capture still starting up.
class GatedFakeMicRecorder extends FakeMicRecorder {
  final startGate = Completer<void>();

  @override
  Future<void> start(RecordConfig config, {required String path}) async {
    lastConfig = config;
    startedPaths.add(path);
    await startGate.future;
  }
}
