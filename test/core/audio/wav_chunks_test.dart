import 'dart:typed_data';

import 'package:enjoy_player/core/audio/wav_chunks.dart';
import 'package:flutter_test/flutter_test.dart';

List<int> _ascii(String text) => text.codeUnits;

List<int> _le16(int v) => [v & 0xff, (v >> 8) & 0xff];
List<int> _le32(int v) => [
  v & 0xff,
  (v >> 8) & 0xff,
  (v >> 16) & 0xff,
  (v >> 24) & 0xff,
];

Uint8List _chunk(String id, List<int> payload) {
  final b = BytesBuilder(copy: false)
    ..add(_ascii(id))
    ..add(_le32(payload.length))
    ..add(payload);
  if (payload.length.isOdd) b.addByte(0);
  return b.toBytes();
}

Uint8List _chunkDeclaring(String id, int declaredSize, List<int> payload) {
  return (BytesBuilder(copy: false)
        ..add(_ascii(id))
        ..add(_le32(declaredSize))
        ..add(payload))
      .toBytes();
}

Uint8List _wav(List<Uint8List> chunks) {
  final body = BytesBuilder(copy: false)..add(_ascii('WAVE'));
  for (final chunk in chunks) {
    body.add(chunk);
  }
  final payload = body.toBytes();
  return (BytesBuilder(copy: false)
        ..add(_ascii('RIFF'))
        ..add(_le32(payload.length))
        ..add(payload))
      .toBytes();
}

Uint8List _fmtPayload({
  int audioFormat = 1,
  int channels = 1,
  int sampleRate = 44100,
  int byteRate = 88200,
  int blockAlign = 2,
  int bitsPerSample = 16,
}) {
  return Uint8List.fromList([
    ..._le16(audioFormat),
    ..._le16(channels),
    ..._le32(sampleRate),
    ..._le32(byteRate),
    ..._le16(blockAlign),
    ..._le16(bitsPerSample),
  ]);
}

void main() {
  test('reads fmt fields and the data extent', () {
    final bytes = _wav([
      _chunk('fmt ', _fmtPayload(channels: 2, sampleRate: 48000)),
      _chunk('data', List<int>.filled(16, 1)),
    ]);

    final chunks = readWavChunks(bytes)!;
    expect(chunks.fmt.audioFormat, 1);
    expect(chunks.fmt.numChannels, 2);
    expect(chunks.fmt.sampleRate, 48000);
    expect(chunks.fmt.byteRate, 88200);
    expect(chunks.fmt.blockAlign, 2);
    expect(chunks.fmt.bitsPerSample, 16);
    expect(chunks.dataSize, 16);
    expect(
      bytes.sublist(chunks.dataStart, chunks.dataStart + chunks.dataSize),
      everyElement(1),
    );
  });

  test('skips odd-sized chunks using RIFF padding', () {
    final bytes = _wav([
      _chunk('JUNK', [1, 2, 3]),
      _chunk('fmt ', _fmtPayload()),
      _chunk('data', List<int>.filled(4, 0)),
    ]);

    final chunks = readWavChunks(bytes);
    expect(chunks, isNotNull);
    expect(chunks!.dataSize, 4);
  });

  test('finds fmt after data', () {
    final bytes = _wav([
      _chunk('data', List<int>.filled(4, 0)),
      _chunk('fmt ', _fmtPayload()),
    ]);

    final chunks = readWavChunks(bytes);
    expect(chunks, isNotNull);
    expect(chunks!.fmt.sampleRate, 44100);
  });

  test('rejects a fmt chunk shorter than 16 bytes', () {
    final bytes = _wav([
      _chunk('fmt ', _fmtPayload().sublist(0, 14)),
      _chunk('data', [1, 2]),
    ]);

    expect(readWavChunks(bytes), isNull);
  });

  test('rejects a truncated data chunk', () {
    final bytes = _wav([
      _chunk('fmt ', _fmtPayload()),
      _chunk('data', List<int>.filled(16, 0)),
    ]);

    expect(readWavChunks(bytes.sublist(0, bytes.length - 4)), isNull);
  });

  test('rejects a data chunk that over-declares its size', () {
    final bytes = _wav([
      _chunk('fmt ', _fmtPayload()),
      _chunkDeclaring('data', 1024, [1, 2, 3, 4]),
    ]);

    expect(readWavChunks(bytes), isNull);
  });

  test('stops before a corrupt trailing chunk once fmt and data are found', () {
    final bytes = _wav([
      _chunk('fmt ', _fmtPayload()),
      _chunk('data', List<int>.filled(4, 0)),
      _chunkDeclaring('LIST', 4096, [0]),
    ]);

    final chunks = readWavChunks(bytes);
    expect(chunks, isNotNull);
    expect(chunks!.dataSize, 4);
  });

  test('rejects non-RIFF input', () {
    expect(readWavChunks(Uint8List(64)), isNull);
  });

  WavFmtLayout fmt({
    required int audioFormat,
    required int numChannels,
    required int bitsPerSample,
    required int blockAlign,
  }) {
    return WavFmtLayout(
      audioFormat: audioFormat,
      numChannels: numChannels,
      sampleRate: 16000,
      byteRate: 16000 * blockAlign,
      bitsPerSample: bitsPerSample,
      blockAlign: blockAlign,
    );
  }

  test('isSupportedWavSampleFormat accepts PCM16, PCM32, and float32', () {
    expect(
      isSupportedWavSampleFormat(
        fmt(audioFormat: 1, numChannels: 1, bitsPerSample: 16, blockAlign: 2),
      ),
      isTrue,
    );
    expect(
      isSupportedWavSampleFormat(
        fmt(audioFormat: 1, numChannels: 2, bitsPerSample: 16, blockAlign: 4),
      ),
      isTrue,
    );
    expect(
      isSupportedWavSampleFormat(
        fmt(audioFormat: 1, numChannels: 1, bitsPerSample: 32, blockAlign: 4),
      ),
      isTrue,
    );
    expect(
      isSupportedWavSampleFormat(
        fmt(audioFormat: 1, numChannels: 2, bitsPerSample: 32, blockAlign: 8),
      ),
      isTrue,
    );
    expect(
      isSupportedWavSampleFormat(
        fmt(audioFormat: 3, numChannels: 2, bitsPerSample: 32, blockAlign: 8),
      ),
      isTrue,
    );
  });

  test('isSupportedWavSampleFormat rejects mismatched layouts', () {
    expect(
      isSupportedWavSampleFormat(
        fmt(audioFormat: 1, numChannels: 1, bitsPerSample: 16, blockAlign: 4),
      ),
      isFalse,
    );
    expect(
      isSupportedWavSampleFormat(
        fmt(audioFormat: 1, numChannels: 1, bitsPerSample: 24, blockAlign: 3),
      ),
      isFalse,
    );
    expect(
      isSupportedWavSampleFormat(
        fmt(audioFormat: 1, numChannels: 1, bitsPerSample: 32, blockAlign: 2),
      ),
      isFalse,
    );
    expect(
      isSupportedWavSampleFormat(
        fmt(audioFormat: 3, numChannels: 1, bitsPerSample: 16, blockAlign: 2),
      ),
      isFalse,
    );
    expect(
      isSupportedWavSampleFormat(
        fmt(audioFormat: 3, numChannels: 1, bitsPerSample: 64, blockAlign: 8),
      ),
      isFalse,
    );
    expect(
      isSupportedWavSampleFormat(
        fmt(audioFormat: 6, numChannels: 1, bitsPerSample: 16, blockAlign: 2),
      ),
      isFalse,
    );
  });

  test('wavFullScaleFor matches each supported format', () {
    expect(
      wavFullScaleFor(
        fmt(audioFormat: 1, numChannels: 1, bitsPerSample: 16, blockAlign: 2),
      ),
      32768.0,
    );
    expect(
      wavFullScaleFor(
        fmt(audioFormat: 1, numChannels: 1, bitsPerSample: 32, blockAlign: 4),
      ),
      2147483648.0,
    );
    expect(
      wavFullScaleFor(
        fmt(audioFormat: 3, numChannels: 1, bitsPerSample: 32, blockAlign: 4),
      ),
      1.0,
    );
  });

  test('WavSampleReader decodes PCM16 stereo with sign extension', () {
    final layout = fmt(
      audioFormat: 1,
      numChannels: 2,
      bitsPerSample: 16,
      blockAlign: 4,
    );
    final data = ByteData(8);
    data.setInt16(0, 1000, Endian.little);
    data.setInt16(2, -3000, Endian.little);
    data.setInt16(4, -32768, Endian.little);
    data.setInt16(6, 32767, Endian.little);
    final reader = WavSampleReader(data.buffer.asUint8List(), layout);
    expect(reader.sampleAt(0, 0), 1000);
    expect(reader.sampleAt(0, 1), -3000);
    expect(reader.sampleAt(1, 0), -32768);
    expect(reader.sampleAt(1, 1), 32767);
  });

  test('WavSampleReader decodes PCM32 and float32 samples', () {
    final pcm32Layout = fmt(
      audioFormat: 1,
      numChannels: 2,
      bitsPerSample: 32,
      blockAlign: 8,
    );
    final pcm32Data = ByteData(16);
    pcm32Data.setInt32(0, 1073741824, Endian.little);
    pcm32Data.setInt32(4, -2147483648, Endian.little);
    pcm32Data.setInt32(8, 0, Endian.little);
    pcm32Data.setInt32(12, -1, Endian.little);
    final pcm32Reader = WavSampleReader(
      pcm32Data.buffer.asUint8List(),
      pcm32Layout,
    );
    expect(pcm32Reader.sampleAt(0, 0), 1073741824);
    expect(pcm32Reader.sampleAt(0, 1), -2147483648);
    expect(pcm32Reader.sampleAt(1, 1), -1);

    final floatLayout = fmt(
      audioFormat: 3,
      numChannels: 2,
      bitsPerSample: 32,
      blockAlign: 8,
    );
    final floatData = ByteData(16);
    floatData.setFloat32(0, 0.5, Endian.little);
    floatData.setFloat32(4, -0.75, Endian.little);
    floatData.setFloat32(8, 1.0, Endian.little);
    floatData.setFloat32(12, 0.0, Endian.little);
    final floatReader = WavSampleReader(
      floatData.buffer.asUint8List(),
      floatLayout,
    );
    expect(floatReader.sampleAt(0, 0), closeTo(0.5, 1e-9));
    expect(floatReader.sampleAt(0, 1), closeTo(-0.75, 1e-9));
    expect(floatReader.sampleAt(1, 0), closeTo(1.0, 1e-9));
    expect(floatReader.sampleAt(1, 1), 0.0);
  });
}
