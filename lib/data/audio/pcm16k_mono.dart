/// Decode Craft audio bytes to 16 kHz mono Float32 for forced alignment.
library;

import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;

import 'package:enjoy_player/core/audio/wav_chunks.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/data/files/ffmpeg_argv_runner.dart';
import 'package:enjoy_player/data/files/ffmpeg_media_probe.dart';
import 'package:flutter/foundation.dart';
import 'package:forced_alignment/forced_alignment.dart';

final _log = logNamed('audio.pcm16k');

/// Thrown when Craft bytes cannot be decoded to 16 kHz mono PCM.
final class Pcm16kDecodeException implements Exception {
  const Pcm16kDecodeException(this.message);
  final String message;

  @override
  String toString() => 'Pcm16kDecodeException($message)';
}

/// Turns WAV (or other FFmpeg-decodable) bytes into 16 kHz mono [Float32List].
///
/// PCM WAV is decoded in-process inside a worker isolate (the frame×channel
/// parse loop and per-sample resample never touch the UI isolate). Other
/// encodings fall back to a temp-file FFmpeg convert (`pcm_s16le -ar 16000
/// -ac 1`): CLI when a binary is on PATH (Windows bundled / Linux),
/// otherwise FFmpegKit (Android / iOS / macOS). Does not import ASR.
Future<Float32List> decodeToPcm16kMono(Uint8List bytes) async {
  final inProcess = await Isolate.run(
    () => decodePcmWavTo16kMono(bytes),
    debugName: 'pcm16k-wav-decode',
  );
  if (inProcess != null && inProcess.isNotEmpty) {
    return inProcess;
  }
  return _ffmpegFallback(bytes);
}

/// True when [pathOrUri] is an HTTP(S) URL (owned cloud library).
///
/// FFmpeg must not fetch these: download with Dart HTTP first, then decode
/// the local file (FFmpegKit TLS is unreliable across Android/iOS/macOS).
bool pcm16kInputIsRemoteHttp(String pathOrUri) =>
    isNetworkMediaInput(pathOrUri);

Future<String> _validatedLocalInput(String pathOrUri) async {
  final input = FfmpegMediaProbe.mediaInputForFfmpeg(pathOrUri);
  if (pcm16kInputIsRemoteHttp(input)) {
    throw Pcm16kDecodeException(
      'HTTP(S) media must be downloaded locally before FFmpeg: $input',
    );
  }
  if (!await File(input).exists()) {
    throw Pcm16kDecodeException('file does not exist: $input');
  }
  return input;
}

/// Decode a local media [pathOrUri] to 16 kHz mono Float32.
///
/// The header sniff plus WAV parse plus resample run inside a worker
/// isolate; when the file is not an in-process-decodable PCM WAV, FFmpeg
/// receives the file **path** directly (no multi-hundred-MB byte round-trip
/// through the UI isolate).
Future<Float32List> decodeFileToPcm16kMono(String pathOrUri) async {
  final input = await _validatedLocalInput(pathOrUri);
  final inProcess = await Isolate.run(
    () => _decodeWavFileTo16kMono(input),
    debugName: 'pcm16k-file-decode',
  );
  if (inProcess != null && inProcess.isNotEmpty) {
    return inProcess;
  }
  return _ffmpegConvertInputToPcm(input, failLabel: 'convert');
}

/// Decode a time window of a local media file to 16 kHz mono Float32.
///
/// Uses **FFmpegKit** on Android / iOS / macOS. Windows and Linux run a CLI
/// `ffmpeg` (bundled next to the app, or on PATH).
Future<Float32List> decodeFileWindowToPcm16kMono({
  required String pathOrUri,
  required double startSeconds,
  required double durationSeconds,
}) async {
  final input = await _validatedLocalInput(pathOrUri);
  final start = startSeconds < 0 ? 0.0 : startSeconds;
  final duration = durationSeconds <= 0 ? 0.05 : durationSeconds;
  return _ffmpegConvertInputToPcm(
    input,
    failLabel: 'window extract',
    tempPrefix: 'enjoy_pcm16k_win_',
    startSeconds: start,
    durationSeconds: duration,
  );
}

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

Float32List? _decodeWavFileTo16kMono(String path) =>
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

Future<T> _withTempDir<T>(
  String prefix,
  Future<T> Function(Directory dir) action,
) async {
  final dir = await Directory.systemTemp.createTemp(prefix);
  try {
    return await action(dir);
  } finally {
    try {
      await dir.delete(recursive: true);
    } on Object catch (e, st) {
      _log.fine('failed to delete temp dir ${dir.path}', e, st);
    }
  }
}

Future<Float32List> _ffmpegFallback(Uint8List bytes) {
  return _withTempDir('enjoy_pcm16k_', (dir) async {
    final input = File('${dir.path}${Platform.pathSeparator}in.bin');
    await input.writeAsBytes(bytes, flush: true);
    return _ffmpegConvertInDir(
      dir: dir,
      input: input.path,
      failLabel: 'convert',
    );
  });
}

/// FFmpeg `-i` [input] → 16 kHz mono PCM.
Future<Float32List> _ffmpegConvertInputToPcm(
  String input, {
  required String failLabel,
  String tempPrefix = 'enjoy_pcm16k_in_',
  double? startSeconds,
  double? durationSeconds,
}) {
  return _withTempDir(
    tempPrefix,
    (dir) => _ffmpegConvertInDir(
      dir: dir,
      input: input,
      failLabel: failLabel,
      startSeconds: startSeconds,
      durationSeconds: durationSeconds,
    ),
  );
}

Future<Float32List> _ffmpegConvertInDir({
  required Directory dir,
  required String input,
  required String failLabel,
  double? startSeconds,
  double? durationSeconds,
}) async {
  final output = File('${dir.path}${Platform.pathSeparator}out.wav');
  await _runFfmpegToWav(
    input: input,
    outputPath: output.path,
    startSeconds: startSeconds,
    durationSeconds: durationSeconds,
    failLabel: failLabel,
  );
  final outputPath = output.path;
  final decoded = await Isolate.run(
    () => _decodeWavFileTo16kMono(outputPath),
    debugName: 'pcm16k-wav-decode',
  );
  if (decoded == null || decoded.isEmpty) {
    throw Pcm16kDecodeException('ffmpeg $failLabel output was not PCM WAV');
  }
  return decoded;
}

/// Android / iOS / macOS ship FFmpegKit. Windows / Linux use a CLI binary.
@visibleForTesting
bool pcm16kUsesFfmpegKit({
  required bool isAndroid,
  required bool isIOS,
  required bool isMacOS,
}) => isAndroid || isIOS || isMacOS;

/// Windows/Linux: bundled or PATH `ffmpeg`. Android/iOS/macOS: FFmpegKit
/// (there is no CLI binary in those app packages).
Future<void> _runFfmpegToWav({
  required String input,
  required String outputPath,
  required String failLabel,
  double? startSeconds,
  double? durationSeconds,
}) async {
  final args = <String>[
    '-hide_banner',
    '-nostdin',
    '-y',
    if (startSeconds != null) ...['-ss', startSeconds.toStringAsFixed(3)],
    if (durationSeconds != null) ...['-t', durationSeconds.toStringAsFixed(3)],
    '-i',
    input,
    '-vn',
    '-ar',
    '$kAlignmentSampleRate',
    '-ac',
    '1',
    '-c:a',
    'pcm_s16le',
    outputPath,
  ];

  final result = await runFfmpegArgv(
    args: args,
    failLabel: failLabel,
    outputPath: outputPath,
  );
  if (!result.succeeded) {
    _log.fine('ffmpeg $failLabel failed (${result.outcome.name})');
    throw Pcm16kDecodeException(
      'ffmpeg $failLabel failed (${result.outcome.name})',
    );
  }
  if (!await File(outputPath).exists()) {
    _log.fine('ffmpeg $failLabel produced no output file');
    throw Pcm16kDecodeException('ffmpeg $failLabel produced no output file');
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
