/// In-process RIFF/WAVE stream and buffer decoder to 16 kHz mono Float32.
library;

import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:enjoy_player/core/audio/wav_chunks.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:forced_alignment/forced_alignment.dart';

/// In-process RIFF WAVE decode + mix-to-mono + resample. Returns null when
/// the payload is not a supported PCM/float WAV.
Float32List? decodePcmWavTo16kMono(Uint8List bytes) {
  final parsed = _parseWav(bytes);
  if (parsed == null || parsed.samples.isEmpty) return null;
  if (parsed.sampleRate == kAlignmentSampleRate) return parsed.samples;
  return resampleToAlignmentRate(parsed.samples, parsed.sampleRate);
}

@visibleForTesting
bool hasRiffWaveHeaderSync(String path) {
  final raf = File(path).openSync(mode: FileMode.read);
  try {
    final header = Uint8List(12);
    if (raf.readIntoSync(header) < 12) return false;
    return header[0] == 0x52 &&
        header[1] == 0x49 &&
        header[2] == 0x46 &&
        header[3] == 0x46 &&
        header[8] == 0x57 &&
        header[9] == 0x41 &&
        header[10] == 0x56 &&
        header[11] == 0x45;
  } finally {
    raf.closeSync();
  }
}

@visibleForTesting
Float32List? decodeWavFileForTest(
  String path, {
  Uint8List Function(String path)? readAllBytes,
}) {
  if (!hasRiffWaveHeaderSync(path)) return null;
  if (readAllBytes != null) {
    return decodePcmWavTo16kMono(readAllBytes(path));
  }
  return _streamDecodeWavFileTo16kMono(path);
}

/// Streams a local PCM/float WAV file into 16 kHz mono [Float32List], or
/// returns null when [path] is not a supported RIFF/WAVE payload.
Float32List? decodeWavFileTo16kMono(String path) =>
    _streamDecodeWavFileTo16kMono(path);

const int _kWavStreamReadBufferBytes = 256 * 1024;

int _wavU16(Uint8List b, int o) => b[o] | (b[o + 1] << 8);

int _wavU32(Uint8List b, int o) =>
    b[o] | (b[o + 1] << 8) | (b[o + 2] << 16) | (b[o + 3] << 24);

bool _wavFourCc(Uint8List bytes, int offset, String ascii) {
  if (offset + 4 > bytes.length) return false;
  for (var i = 0; i < 4; i++) {
    if (bytes[offset + i] != ascii.codeUnitAt(i)) return false;
  }
  return true;
}

int _readExactSync(RandomAccessFile raf, Uint8List buffer, int count) {
  var total = 0;
  while (total < count) {
    final read = raf.readIntoSync(buffer, total, count);
    if (read <= 0) break;
    total += read;
  }
  return total;
}

WavChunks? _readWavChunksFromFile(RandomAccessFile raf, int fileLength) {
  if (fileLength < 44) return null;
  final riffHeader = Uint8List(12);
  raf.setPositionSync(0);
  if (_readExactSync(raf, riffHeader, 12) < 12) return null;
  if (!_wavFourCc(riffHeader, 0, 'RIFF') ||
      !_wavFourCc(riffHeader, 8, 'WAVE')) {
    return null;
  }

  WavFmtLayout? fmt;
  int? dataStart;
  int? dataSize;
  final chunkHeader = Uint8List(8);
  final fmtBytes = Uint8List(16);

  var offset = 12;
  while (offset + 8 <= fileLength) {
    raf.setPositionSync(offset);
    if (_readExactSync(raf, chunkHeader, 8) < 8) return null;
    final chunkSize = _wavU32(chunkHeader, 4);
    final chunkData = offset + 8;
    if (chunkData + chunkSize > fileLength) return null;

    if (_wavFourCc(chunkHeader, 0, 'fmt ')) {
      if (chunkSize < 16) return null;
      if (_readExactSync(raf, fmtBytes, 16) < 16) return null;
      fmt = WavFmtLayout(
        audioFormat: _wavU16(fmtBytes, 0),
        numChannels: _wavU16(fmtBytes, 2),
        sampleRate: _wavU32(fmtBytes, 4),
        byteRate: _wavU32(fmtBytes, 8),
        blockAlign: _wavU16(fmtBytes, 12),
        bitsPerSample: _wavU16(fmtBytes, 14),
      );
    } else if (_wavFourCc(chunkHeader, 0, 'data')) {
      dataStart = chunkData;
      dataSize = chunkSize;
    }

    if (fmt != null && dataStart != null) break;

    final padded = chunkSize + (chunkSize.isOdd ? 1 : 0);
    offset = chunkData + padded;
  }

  if (fmt == null || dataStart == null || dataSize == null || dataSize <= 0) {
    return null;
  }
  return WavChunks(fmt: fmt, dataStart: dataStart, dataSize: dataSize);
}

void _mixChunkToMono({
  required Uint8List rawBuf,
  required int frames,
  required WavFmtLayout fmt,
  required double fullScale,
  required Float32List out,
  required int outOffset,
}) {
  final channels = fmt.numChannels;
  final reader = WavSampleReader(rawBuf, fmt);
  for (var i = 0; i < frames; i++) {
    var sum = 0.0;
    for (var ch = 0; ch < channels; ch++) {
      sum += reader.sampleAt(i, ch) / fullScale;
    }
    out[outOffset + i] = sum / channels;
  }
}

Float32List? _streamDecodeWavFileTo16kMono(String path) {
  final raf = File(path).openSync(mode: FileMode.read);
  try {
    final fileLength = raf.lengthSync();
    final chunks = _readWavChunksFromFile(raf, fileLength);
    if (chunks == null) return null;

    final fmt = chunks.fmt;
    final channels = fmt.numChannels;
    final rate = fmt.sampleRate;
    final align = fmt.blockAlign;
    if (channels <= 0 || rate <= 0 || align <= 0) return null;
    if (!isSupportedWavSampleFormat(fmt)) return null;

    final available = math.min(chunks.dataSize, fileLength - chunks.dataStart);
    final totalFrames = available ~/ align;
    if (totalFrames <= 0) return null;

    final fullScale = wavFullScaleFor(fmt);
    final maxChunkFrames = math.max(2, _kWavStreamReadBufferBytes ~/ align);
    final bufFrames = math.min(maxChunkFrames, totalFrames);
    final rawBuf = Uint8List(bufFrames * align);

    raf.setPositionSync(chunks.dataStart);

    if (rate == kAlignmentSampleRate) {
      final out = Float32List(totalFrames);
      var frameOffset = 0;
      while (frameOffset < totalFrames) {
        final framesToRead = math.min(bufFrames, totalFrames - frameOffset);
        final bytesRead = _readExactSync(raf, rawBuf, framesToRead * align);
        final actualFrames = bytesRead ~/ align;
        if (actualFrames <= 0) break;
        _mixChunkToMono(
          rawBuf: rawBuf,
          frames: actualFrames,
          fmt: fmt,
          fullScale: fullScale,
          out: out,
          outOffset: frameOffset,
        );
        frameOffset += actualFrames;
      }
      return frameOffset == 0 ? null : out;
    }

    final outLength = (totalFrames * kAlignmentSampleRate / rate).round();
    if (outLength <= 0) return null;
    final out = Float32List(outLength);
    final last = totalFrames - 1;
    final monoBuf = Float32List(bufFrames);

    var outIdx = 0;
    var chunkStart = 0;
    var hasPending = false;
    var pendingFrame = 0;
    var pendingSample = 0.0;

    while (chunkStart < totalFrames && outIdx < outLength) {
      final framesToRead = math.min(bufFrames, totalFrames - chunkStart);
      final bytesRead = _readExactSync(raf, rawBuf, framesToRead * align);
      final actualFrames = bytesRead ~/ align;
      if (actualFrames <= 0) break;

      _mixChunkToMono(
        rawBuf: rawBuf,
        frames: actualFrames,
        fmt: fmt,
        fullScale: fullScale,
        out: monoBuf,
        outOffset: 0,
      );
      final chunkEnd = chunkStart + actualFrames;

      if (hasPending) {
        while (outIdx < outLength) {
          final src = outIdx * rate / kAlignmentSampleRate;
          final i0 = src.floor().clamp(0, last);
          if (i0 != pendingFrame) break;
          final t = src - i0;
          out[outIdx++] = pendingSample * (1 - t) + monoBuf[0] * t;
        }
        hasPending = false;
      }

      while (outIdx < outLength) {
        final src = outIdx * rate / kAlignmentSampleRate;
        final i0 = src.floor().clamp(0, last);
        final i1 = (i0 + 1).clamp(0, last);
        if (i0 >= chunkEnd) break;
        if (i1 >= chunkEnd) {
          pendingFrame = i0;
          pendingSample = monoBuf[i0 - chunkStart];
          hasPending = true;
          break;
        }
        final t = src - i0;
        out[outIdx++] =
            monoBuf[i0 - chunkStart] * (1 - t) + monoBuf[i1 - chunkStart] * t;
      }

      chunkStart = chunkEnd;
    }

    return outIdx == 0 ? null : out;
  } finally {
    raf.closeSync();
  }
}

final class _ParsedWav {
  const _ParsedWav({required this.sampleRate, required this.samples});
  final int sampleRate;
  final Float32List samples;
}

_ParsedWav? _parseWav(Uint8List bytes) {
  final chunks = readWavChunks(bytes);
  if (chunks == null) return null;

  final fmt = chunks.fmt;
  final channels = fmt.numChannels;
  final rate = fmt.sampleRate;
  final align = fmt.blockAlign;
  if (channels <= 0 || rate <= 0 || align <= 0) return null;
  if (!isSupportedWavSampleFormat(fmt)) return null;

  final end = math.min(chunks.dataStart + chunks.dataSize, bytes.length);
  if (end <= chunks.dataStart) return null;
  final data = Uint8List.sublistView(bytes, chunks.dataStart, end);
  final frames = data.length ~/ align;
  if (frames <= 0) return null;

  final reader = WavSampleReader(data, fmt);
  final fullScale = wavFullScaleFor(fmt);
  final samples = Float32List(frames);
  for (var i = 0; i < frames; i++) {
    var sum = 0.0;
    for (var ch = 0; ch < channels; ch++) {
      sum += reader.sampleAt(i, ch) / fullScale;
    }
    samples[i] = sum / channels;
  }
  return _ParsedWav(sampleRate: rate, samples: samples);
}
