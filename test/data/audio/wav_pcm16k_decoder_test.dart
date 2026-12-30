import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:forced_alignment/forced_alignment.dart';

import 'package:enjoy_player/data/audio/wav_pcm16k_decoder.dart';

import '../../helpers/temp_dir_cleanup.dart';

void _writeAscii(Uint8List bytes, int offset, String value) {
  for (var i = 0; i < value.length; i++) {
    bytes[offset + i] = value.codeUnitAt(i);
  }
}

Uint8List _buildWav({
  required int audioFormat,
  required int channels,
  required int sampleRate,
  required int bitsPerSample,
  required Uint8List data,
  int? blockAlignOverride,
  int? fmtChunkSizeOverride,
  int? dataChunkSizeOverride,
  List<({String id, Uint8List payload})> preFmtChunks = const [],
  List<({String id, Uint8List payload})> preDataChunks = const [],
  bool includeDataChunk = true,
  String riffMagic = 'RIFF',
  String waveMagic = 'WAVE',
}) {
  final align = blockAlignOverride ?? (channels * (bitsPerSample ~/ 8));
  final builder = BytesBuilder(copy: false);

  final fmtPayloadSize = fmtChunkSizeOverride ?? 16;
  final fmtSize = fmtPayloadSize < 16 ? fmtPayloadSize : 16;
  final body = BytesBuilder(copy: false);

  void appendChunk(String id, Uint8List payload, {int? sizeOverride}) {
    final header = Uint8List(8);
    _writeAscii(header, 0, id);
    ByteData.sublistView(
      header,
    ).setUint32(4, sizeOverride ?? payload.length, Endian.little);
    body.add(header);
    body.add(payload);
    if (payload.length.isOdd) {
      body.addByte(0);
    }
  }

  for (final chunk in preFmtChunks) {
    appendChunk(chunk.id, chunk.payload);
  }

  final fmtPayload = Uint8List(fmtSize);
  final fmtBd = ByteData.sublistView(fmtPayload);
  if (fmtSize >= 16) {
    fmtBd.setUint16(0, audioFormat, Endian.little);
    fmtBd.setUint16(2, channels, Endian.little);
    fmtBd.setUint32(4, sampleRate, Endian.little);
    fmtBd.setUint32(8, sampleRate * align, Endian.little);
    fmtBd.setUint16(12, align, Endian.little);
    fmtBd.setUint16(14, bitsPerSample, Endian.little);
  }
  appendChunk('fmt ', fmtPayload, sizeOverride: fmtChunkSizeOverride);

  for (final chunk in preDataChunks) {
    appendChunk(chunk.id, chunk.payload);
  }

  if (includeDataChunk) {
    final dataHeader = Uint8List(8);
    _writeAscii(dataHeader, 0, 'data');
    ByteData.sublistView(
      dataHeader,
    ).setUint32(4, dataChunkSizeOverride ?? data.length, Endian.little);
    body.add(dataHeader);
    body.add(data);
  }

  final bodyBytes = body.takeBytes();
  final header = Uint8List(12);
  _writeAscii(header, 0, riffMagic);
  ByteData.sublistView(
    header,
  ).setUint32(4, 4 + bodyBytes.length, Endian.little);
  _writeAscii(header, 8, waveMagic);
  builder.add(header);
  builder.add(bodyBytes);
  return builder.takeBytes();
}

Uint8List _pcm16Data(
  int frames,
  int channels,
  int Function(int frame, int channel) sampleAt,
) {
  final out = Uint8List(frames * channels * 2);
  final bd = ByteData.sublistView(out);
  var offset = 0;
  for (var f = 0; f < frames; f++) {
    for (var ch = 0; ch < channels; ch++) {
      bd.setInt16(offset, sampleAt(f, ch), Endian.little);
      offset += 2;
    }
  }
  return out;
}

Uint8List _pcm32Data(
  int frames,
  int channels,
  int Function(int frame, int channel) sampleAt,
) {
  final out = Uint8List(frames * channels * 4);
  final bd = ByteData.sublistView(out);
  var offset = 0;
  for (var f = 0; f < frames; f++) {
    for (var ch = 0; ch < channels; ch++) {
      bd.setInt32(offset, sampleAt(f, ch), Endian.little);
      offset += 4;
    }
  }
  return out;
}

Uint8List _float32Data(
  int frames,
  int channels,
  double Function(int frame, int channel) sampleAt,
) {
  final out = Uint8List(frames * channels * 4);
  final bd = ByteData.sublistView(out);
  var offset = 0;
  for (var f = 0; f < frames; f++) {
    for (var ch = 0; ch < channels; ch++) {
      bd.setFloat32(offset, sampleAt(f, ch), Endian.little);
      offset += 4;
    }
  }
  return out;
}

void main() {
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('wav_pcm16k_decoder_test_');
  });

  tearDown(() {
    deleteTempDir(tempDir);
  });

  File writeTempFile(String name, Uint8List bytes) {
    final file = File('${tempDir.path}${Platform.pathSeparator}$name');
    file.writeAsBytesSync(bytes, flush: true);
    return file;
  }

  group('decodePcmWavTo16kMono', () {
    test('passes through 16 kHz mono PCM16 without resampling', () {
      const frames = 320;
      final wav = _buildWav(
        audioFormat: 1,
        channels: 1,
        sampleRate: kAlignmentSampleRate,
        bitsPerSample: 16,
        data: _pcm16Data(frames, 1, (f, _) => ((f % 40) - 20) * 500),
      );

      final decoded = decodePcmWavTo16kMono(wav);

      expect(decoded, isNotNull);
      expect(decoded!.length, frames);
      expect(decoded[0], closeTo(-10000 / 32768.0, 1e-6));
      expect(decoded[20], closeTo(0.0, 1e-6));
      expect(decoded[39], closeTo(9500 / 32768.0, 1e-6));
    });

    test('mixes 16 kHz stereo PCM16 to mono', () {
      const frames = 160;
      final wav = _buildWav(
        audioFormat: 1,
        channels: 2,
        sampleRate: kAlignmentSampleRate,
        bitsPerSample: 16,
        data: _pcm16Data(frames, 2, (f, ch) => ch == 0 ? 16384 : -8192),
      );

      final decoded = decodePcmWavTo16kMono(wav);

      expect(decoded, isNotNull);
      expect(decoded!.length, frames);
      expect(decoded.first, closeTo(0.125, 1e-6));
      expect(decoded.last, closeTo(0.125, 1e-6));
    });

    test('resamples PCM16 from 44.1 kHz, 48 kHz, and 8 kHz', () {
      for (final rate in [44100, 48000, 8000]) {
        const frames = 4410;
        final wav = _buildWav(
          audioFormat: 1,
          channels: 1,
          sampleRate: rate,
          bitsPerSample: 16,
          data: _pcm16Data(frames, 1, (_, _) => 4096),
        );

        final decoded = decodePcmWavTo16kMono(wav);
        final expectedLength = (frames * kAlignmentSampleRate / rate).round();

        expect(decoded, isNotNull, reason: 'sampleRate=$rate');
        expect(decoded!.length, closeTo(expectedLength, 2));
        expect(decoded.first, closeTo(4096 / 32768.0, 1e-4));
      }
    });

    test('returns null for unsupported PCM8 and PCM24 formats', () {
      final pcm8 = _buildWav(
        audioFormat: 1,
        channels: 1,
        sampleRate: kAlignmentSampleRate,
        bitsPerSample: 8,
        data: Uint8List.fromList(List<int>.filled(64, 128)),
      );
      final pcm24 = _buildWav(
        audioFormat: 1,
        channels: 1,
        sampleRate: kAlignmentSampleRate,
        bitsPerSample: 24,
        data: Uint8List(64 * 3),
      );

      expect(decodePcmWavTo16kMono(pcm8), isNull);
      expect(decodePcmWavTo16kMono(pcm24), isNull);
    });

    test('decodes PCM32 stereo and IEEE float32 stereo', () {
      const frames = 64;
      final pcm32 = _buildWav(
        audioFormat: 1,
        channels: 2,
        sampleRate: kAlignmentSampleRate,
        bitsPerSample: 32,
        data: _pcm32Data(
          frames,
          2,
          (_, ch) => ch == 0 ? 1073741824 : -2147483648,
        ),
      );
      final float32 = _buildWav(
        audioFormat: 3,
        channels: 2,
        sampleRate: kAlignmentSampleRate,
        bitsPerSample: 32,
        data: _float32Data(frames, 2, (_, ch) => ch == 0 ? 0.5 : -0.25),
      );

      final decodedPcm32 = decodePcmWavTo16kMono(pcm32);
      final decodedFloat32 = decodePcmWavTo16kMono(float32);

      expect(decodedPcm32, isNotNull);
      expect(decodedPcm32!.first, closeTo(-0.25, 1e-6));
      expect(decodedFloat32, isNotNull);
      expect(decodedFloat32!.first, closeTo(0.125, 1e-6));
    });

    test('skips padded odd-length junk chunks before fmt and data', () {
      const frames = 120;
      final wav = _buildWav(
        audioFormat: 1,
        channels: 1,
        sampleRate: kAlignmentSampleRate,
        bitsPerSample: 16,
        preFmtChunks: [
          (id: 'JUNK', payload: Uint8List.fromList([1, 2, 3, 4, 5])),
        ],
        preDataChunks: [
          (id: 'LIST', payload: Uint8List.fromList([9, 8, 7])),
        ],
        data: _pcm16Data(frames, 1, (_, _) => 2048),
      );

      final decoded = decodePcmWavTo16kMono(wav);

      expect(decoded, isNotNull);
      expect(decoded!.length, frames);
      expect(decoded.first, closeTo(2048 / 32768.0, 1e-6));
    });

    test(
      'returns null for malformed, truncated, unsupported, or empty data',
      () {
        final validData = _pcm16Data(32, 1, (_, _) => 100);
        final cases = <String, Uint8List>{
          'too short': Uint8List(20),
          'bad riff': _buildWav(
            audioFormat: 1,
            channels: 1,
            sampleRate: kAlignmentSampleRate,
            bitsPerSample: 16,
            data: validData,
            riffMagic: 'XXXX',
          ),
          'bad wave': _buildWav(
            audioFormat: 1,
            channels: 1,
            sampleRate: kAlignmentSampleRate,
            bitsPerSample: 16,
            data: validData,
            waveMagic: 'AVI ',
          ),
          'short fmt': _buildWav(
            audioFormat: 1,
            channels: 1,
            sampleRate: kAlignmentSampleRate,
            bitsPerSample: 16,
            data: validData,
            fmtChunkSizeOverride: 12,
          ),
          'missing data': _buildWav(
            audioFormat: 1,
            channels: 1,
            sampleRate: kAlignmentSampleRate,
            bitsPerSample: 16,
            data: Uint8List(0),
            includeDataChunk: false,
          ),
          'truncated data': _buildWav(
            audioFormat: 1,
            channels: 1,
            sampleRate: kAlignmentSampleRate,
            bitsPerSample: 16,
            data: validData,
            dataChunkSizeOverride: validData.length + 100,
          ),
          'zero channels': _buildWav(
            audioFormat: 1,
            channels: 0,
            sampleRate: kAlignmentSampleRate,
            bitsPerSample: 16,
            blockAlignOverride: 2,
            data: validData,
          ),
          'zero sampleRate': _buildWav(
            audioFormat: 1,
            channels: 1,
            sampleRate: 0,
            bitsPerSample: 16,
            data: validData,
          ),
          'wrong blockAlign': _buildWav(
            audioFormat: 1,
            channels: 1,
            sampleRate: kAlignmentSampleRate,
            bitsPerSample: 16,
            blockAlignOverride: 4,
            data: validData,
          ),
          'unsupported codec': _buildWav(
            audioFormat: 6,
            channels: 1,
            sampleRate: kAlignmentSampleRate,
            bitsPerSample: 16,
            data: validData,
          ),
          'empty data': _buildWav(
            audioFormat: 1,
            channels: 1,
            sampleRate: kAlignmentSampleRate,
            bitsPerSample: 16,
            data: Uint8List(0),
          ),
        };

        for (final entry in cases.entries) {
          expect(decodePcmWavTo16kMono(entry.value), isNull, reason: entry.key);
        }
      },
    );
  });

  group('hasRiffWaveHeaderSync', () {
    test('returns true for RIFF/WAVE and false for too-short or non-WAV', () {
      final valid = writeTempFile(
        'valid.wav',
        Uint8List.fromList('RIFF\x24\x00\x00\x00WAVE'.codeUnits),
      );
      final shortFile = writeTempFile(
        'short.wav',
        Uint8List.fromList('RIFF\x00\x00'.codeUnits),
      );
      final nonRiff = writeTempFile(
        'non_riff.bin',
        Uint8List.fromList('OggS\x00\x00\x00\x00WAVE'.codeUnits),
      );
      final nonWave = writeTempFile(
        'non_wave.avi',
        Uint8List.fromList('RIFF\x24\x00\x00\x00AVI '.codeUnits),
      );

      expect(hasRiffWaveHeaderSync(valid.path), isTrue);
      expect(hasRiffWaveHeaderSync(shortFile.path), isFalse);
      expect(hasRiffWaveHeaderSync(nonRiff.path), isFalse);
      expect(hasRiffWaveHeaderSync(nonWave.path), isFalse);
    });
  });

  group('decodeWavFileTo16kMono and decodeWavFileForTest', () {
    test(
      'streams 16 kHz mono and stereo passthrough matching memory decode',
      () {
        final cases = [
          _buildWav(
            audioFormat: 1,
            channels: 1,
            sampleRate: kAlignmentSampleRate,
            bitsPerSample: 16,
            data: _pcm16Data(500, 1, (f, _) => ((f * 53) % 10000) - 5000),
          ),
          _buildWav(
            audioFormat: 1,
            channels: 2,
            sampleRate: kAlignmentSampleRate,
            bitsPerSample: 16,
            data: _pcm16Data(
              80000,
              2,
              (f, ch) => ((f * 17 + ch * 1200) % 16000) - 8000,
            ),
          ),
        ];

        for (var i = 0; i < cases.length; i++) {
          final bytes = cases[i];
          final file = writeTempFile('passthrough_$i.wav', bytes);
          final expected = decodePcmWavTo16kMono(bytes)!;
          final actual = decodeWavFileTo16kMono(file.path);

          expect(actual, isNotNull);
          expect(actual!.length, expected.length);
          for (var j = 0; j < actual.length; j += 137) {
            expect(actual[j], closeTo(expected[j], 1e-6));
          }
        }
      },
    );

    test('streams resample across the 256 KB read buffer boundary', () {
      final monoBytes = _buildWav(
        audioFormat: 1,
        channels: 1,
        sampleRate: 48000,
        bitsPerSample: 16,
        preFmtChunks: [
          (id: 'JUNK', payload: Uint8List.fromList([1, 2, 3])),
        ],
        data: _pcm16Data(160000, 1, (f, _) => ((f * 31) % 18000) - 9000),
      );
      final stereoBytes = _buildWav(
        audioFormat: 1,
        channels: 2,
        sampleRate: 44100,
        bitsPerSample: 16,
        preDataChunks: [
          (id: 'LIST', payload: Uint8List.fromList([4, 5, 6, 7, 8])),
        ],
        data: _pcm16Data(
          100000,
          2,
          (f, ch) => ((f * 23 + ch * 900) % 14000) - 7000,
        ),
      );

      expect(monoBytes.length, greaterThan(256 * 1024));
      expect(stereoBytes.length, greaterThan(256 * 1024));

      for (final (name, bytes) in [
        ('mono_48k.wav', monoBytes),
        ('stereo_44k.wav', stereoBytes),
      ]) {
        final file = writeTempFile(name, bytes);
        final expected = decodePcmWavTo16kMono(bytes)!;
        final actual = decodeWavFileForTest(file.path);

        expect(actual, isNotNull, reason: name);
        expect(actual!.length, expected.length, reason: name);
        for (var j = 0; j < actual.length; j += 211) {
          expect(actual[j], closeTo(expected[j], 1e-6), reason: '$name[$j]');
        }
      }
    });

    test('returns null for non-WAV and invalid WAV files', () {
      final nonWav = writeTempFile(
        'not_wav.bin',
        Uint8List.fromList(List<int>.filled(64, 7)),
      );
      final emptyDataWav = writeTempFile(
        'empty.wav',
        _buildWav(
          audioFormat: 1,
          channels: 1,
          sampleRate: kAlignmentSampleRate,
          bitsPerSample: 16,
          data: Uint8List(0),
        ),
      );
      final pcm8Wav = writeTempFile(
        'pcm8.wav',
        _buildWav(
          audioFormat: 1,
          channels: 1,
          sampleRate: kAlignmentSampleRate,
          bitsPerSample: 8,
          data: Uint8List.fromList(List<int>.filled(64, 128)),
        ),
      );

      var readAllCalled = false;
      expect(decodeWavFileTo16kMono(nonWav.path), isNull);
      expect(decodeWavFileTo16kMono(emptyDataWav.path), isNull);
      expect(decodeWavFileTo16kMono(pcm8Wav.path), isNull);
      expect(
        decodeWavFileForTest(
          nonWav.path,
          readAllBytes: (_) {
            readAllCalled = true;
            return Uint8List(0);
          },
        ),
        isNull,
      );
      expect(readAllCalled, isFalse);
    });

    test('uses custom readAllBytes callback when header is RIFF/WAVE', () {
      final wavBytes = _buildWav(
        audioFormat: 1,
        channels: 1,
        sampleRate: kAlignmentSampleRate,
        bitsPerSample: 16,
        data: _pcm16Data(32, 1, (_, _) => 16384),
      );
      final file = writeTempFile('custom_reader.wav', wavBytes);
      String? seenPath;

      final decoded = decodeWavFileForTest(
        file.path,
        readAllBytes: (path) {
          seenPath = path;
          return wavBytes;
        },
      );

      expect(seenPath, file.path);
      expect(decoded, isNotNull);
      expect(decoded!.length, 32);
      expect(decoded.first, closeTo(0.5, 1e-6));
    });
  });
}
