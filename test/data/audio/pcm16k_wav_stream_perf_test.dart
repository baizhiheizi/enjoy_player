@Tags(['perf'])
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:enjoy_player/data/audio/pcm16k_mono.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List _buildLargeStereoWavBytes({required int frames}) {
  const channels = 2;
  const sampleRate = 48000;
  const align = channels * 2;
  final dataLen = frames * align;
  final bytes = Uint8List(44 + dataLen);
  final bd = ByteData.sublistView(bytes);
  void ascii(int o, String s) {
    for (var i = 0; i < s.length; i++) {
      bytes[o + i] = s.codeUnitAt(i);
    }
  }

  ascii(0, 'RIFF');
  bd.setUint32(4, 36 + dataLen, Endian.little);
  ascii(8, 'WAVE');
  ascii(12, 'fmt ');
  bd.setUint32(16, 16, Endian.little);
  bd.setUint16(20, 1, Endian.little);
  bd.setUint16(22, channels, Endian.little);
  bd.setUint32(24, sampleRate, Endian.little);
  bd.setUint32(28, sampleRate * align, Endian.little);
  bd.setUint16(32, align, Endian.little);
  bd.setUint16(34, 16, Endian.little);
  ascii(36, 'data');
  bd.setUint32(40, dataLen, Endian.little);
  for (var i = 0; i < frames * channels; i++) {
    bd.setInt16(44 + i * 2, (i * 13) & 0x3fff, Endian.little);
  }
  return bytes;
}

void main() {
  test(
    'bench (local only): WAV file decode legacy readAsBytesSync vs streaming',
    () async {
      final mode = Platform.environment['PCM16K_WAV_BENCH_MODE'] ?? 'stream';
      final root = Directory.systemTemp.createTempSync('enjoy_wav_bench_');
      addTearDown(() {
        if (root.existsSync()) root.deleteSync(recursive: true);
      });
      final wavFile = File('${root.path}${Platform.pathSeparator}sample.wav');
      final rawBytes = _buildLargeStereoWavBytes(frames: 48000 * 60);
      await wavFile.writeAsBytes(rawBytes, flush: true);

      decodeWavFileForTest(
        wavFile.path,
        readAllBytes: mode == 'legacy'
            ? (p) => File(p).readAsBytesSync()
            : null,
      );

      final beforeRss = ProcessInfo.currentRss;
      var peakRss = beforeRss;
      var sink = 0;
      final sw = Stopwatch()..start();
      for (var i = 0; i < 3; i++) {
        final pcm = decodeWavFileForTest(
          wavFile.path,
          readAllBytes: mode == 'legacy'
              ? (p) => File(p).readAsBytesSync()
              : null,
        )!;
        sink += pcm.length;
        final rss = ProcessInfo.currentRss;
        if (rss > peakRss) peakRss = rss;
      }
      sw.stop();
      // ignore: avoid_print
      print(
        'pcm16k wav bench ($mode, 11.5MB 48kHz stereo x3): '
        '${sw.elapsedMilliseconds}ms rssDeltaMiB='
        '${((peakRss - beforeRss) / (1024 * 1024)).toStringAsFixed(2)} sink=$sink',
      );
      expect(sink, greaterThan(0));
    },
    skip: 'Local-only microbenchmark; run with --run-skipped.',
  );
}
