/// Shared RIFF/WAVE container reader for every WAV consumer.
library;

import 'dart:typed_data';

/// Parsed `fmt ` chunk fields.
final class WavFmtLayout {
  const WavFmtLayout({
    required this.audioFormat,
    required this.numChannels,
    required this.sampleRate,
    required this.byteRate,
    required this.bitsPerSample,
    required this.blockAlign,
  });

  /// 1 = PCM integer, 3 = IEEE float (common for Windows MF captures).
  final int audioFormat;
  final int numChannels;
  final int sampleRate;
  final int byteRate;
  final int bitsPerSample;
  final int blockAlign;
}

/// `fmt ` chunk format codes (see [WavFmtLayout.audioFormat]).
const kWavFormatPcm = 0x0001;
const kWavFormatIeeeFloat = 0x0003;

/// Whether [fmt] describes a sample layout [WavSampleReader] can decode:
/// PCM integer at 16 or 32 bits, or IEEE float at 32 bits, with
/// `blockAlign` matching the channel count.
bool isSupportedWavSampleFormat(WavFmtLayout fmt) {
  if (fmt.audioFormat == kWavFormatPcm) {
    return (fmt.bitsPerSample == 16 && fmt.blockAlign == 2 * fmt.numChannels) ||
        (fmt.bitsPerSample == 32 && fmt.blockAlign == 4 * fmt.numChannels);
  }
  if (fmt.audioFormat == kWavFormatIeeeFloat) {
    return fmt.bitsPerSample == 32 && fmt.blockAlign == 4 * fmt.numChannels;
  }
  return false;
}

/// Full-scale magnitude for [fmt]: 32768 for PCM16, 2^31 for PCM32, 1 for
/// IEEE float.
double wavFullScaleFor(WavFmtLayout fmt) {
  if (fmt.audioFormat == kWavFormatIeeeFloat) return 1.0;
  return fmt.bitsPerSample == 16 ? 32768.0 : 2147483648.0;
}

/// Decodes raw samples from a WAV `data` chunk.
///
/// [fmt] must satisfy [isSupportedWavSampleFormat]. Samples are returned in
/// the format's native units (signed integers for PCM, unit-range for
/// float); divide by [wavFullScaleFor] to normalize.
final class WavSampleReader {
  WavSampleReader(Uint8List data, WavFmtLayout fmt)
    : _data = data,
      _fmt = fmt,
      _bytesPerSample = fmt.bitsPerSample ~/ 8;

  final Uint8List _data;
  final WavFmtLayout _fmt;
  final int _bytesPerSample;
  late final ByteData _byteData = ByteData.sublistView(_data);

  /// Raw sample at [frame] / [channel].
  double sampleAt(int frame, int channel) {
    final offset = frame * _fmt.blockAlign + channel * _bytesPerSample;
    if (_fmt.audioFormat == kWavFormatPcm && _fmt.bitsPerSample == 16) {
      final s = _data[offset] | (_data[offset + 1] << 8);
      return (s > 32767 ? s - 65536 : s).toDouble();
    }
    if (_fmt.audioFormat == kWavFormatPcm) {
      return _byteData.getInt32(offset, Endian.little).toDouble();
    }
    return _byteData.getFloat32(offset, Endian.little);
  }
}

/// The `fmt ` layout plus the `data` chunk extent.
final class WavChunks {
  const WavChunks({
    required this.fmt,
    required this.dataStart,
    required this.dataSize,
  });

  final WavFmtLayout fmt;
  final int dataStart;
  final int dataSize;
}

/// Walks the RIFF container and returns the `fmt ` fields and `data` extent.
///
/// Returns `null` when [bytes] is not RIFF/WAVE, a required chunk is missing
/// or truncated, or the `fmt ` chunk is shorter than the 16-byte PCM layout.
WavChunks? readWavChunks(Uint8List bytes) =>
    _readWavChunks(bytes, requireFullDataChunk: true);

/// Parses `fmt ` and the `data` header offset from a partial file prefix
/// without requiring all of `data` to fit inside [bytes].
WavChunks? readWavChunksFromHeaderPrefix(Uint8List bytes) =>
    _readWavChunks(bytes, requireFullDataChunk: false);

WavChunks? _readWavChunks(
  Uint8List bytes, {
  required bool requireFullDataChunk,
}) {
  if (bytes.length < 44) return null;
  if (!_fourCc(bytes, 0, 'RIFF') || !_fourCc(bytes, 8, 'WAVE')) return null;

  WavFmtLayout? fmt;
  int? dataStart;
  int? dataSize;

  var offset = 12;
  while (offset + 8 <= bytes.length) {
    final chunkSize = _u32(bytes, offset + 4);
    final chunkData = offset + 8;
    final isData = _fourCc(bytes, offset, 'data');
    if (chunkData + chunkSize > bytes.length &&
        !(isData && !requireFullDataChunk)) {
      return null;
    }

    if (_fourCc(bytes, offset, 'fmt ')) {
      if (chunkSize < 16) return null;
      fmt = WavFmtLayout(
        audioFormat: _u16(bytes, chunkData),
        numChannels: _u16(bytes, chunkData + 2),
        sampleRate: _u32(bytes, chunkData + 4),
        byteRate: _u32(bytes, chunkData + 8),
        blockAlign: _u16(bytes, chunkData + 12),
        bitsPerSample: _u16(bytes, chunkData + 14),
      );
    } else if (isData) {
      dataStart = chunkData;
      dataSize = chunkSize;
    }

    if (fmt != null && dataStart != null) break;

    final padded = chunkSize + (chunkSize.isOdd ? 1 : 0);
    offset += 8 + padded;
  }

  final layout = fmt;
  final start = dataStart;
  final size = dataSize;
  if (layout == null || start == null || size == null || size <= 0) {
    return null;
  }
  return WavChunks(fmt: layout, dataStart: start, dataSize: size);
}

bool _fourCc(Uint8List bytes, int offset, String ascii) {
  if (offset + 4 > bytes.length) return false;
  for (var i = 0; i < 4; i++) {
    if (bytes[offset + i] != ascii.codeUnitAt(i)) return false;
  }
  return true;
}

int _u16(Uint8List b, int o) => b[o] | (b[o + 1] << 8);
int _u32(Uint8List b, int o) =>
    b[o] | (b[o + 1] << 8) | (b[o + 2] << 16) | (b[o + 3] << 24);
