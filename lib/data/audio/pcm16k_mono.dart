/// Decode Craft audio bytes to 16 kHz mono Float32 for forced alignment.
library;

import 'dart:io';
import 'dart:isolate';

import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/data/audio/wav_pcm16k_decoder.dart';
import 'package:enjoy_player/data/files/ffmpeg_argv_runner.dart';
import 'package:enjoy_player/data/files/ffmpeg_media_probe.dart';
import 'package:flutter/foundation.dart';
import 'package:forced_alignment/forced_alignment.dart';

export 'package:enjoy_player/data/audio/wav_pcm16k_decoder.dart'
    show decodePcmWavTo16kMono, decodeWavFileForTest, hasRiffWaveHeaderSync;

final _log = logNamed('audio.pcm16k');

/// Default wall-clock budget for decoding a local file or macro-chunk window.
const Duration kPcm16kDefaultTimeout = Duration(seconds: 60);

final class _AlignmentFfmpegCancellation implements FfmpegCancellation {
  const _AlignmentFfmpegCancellation(this._token);

  final AlignmentCancelToken _token;

  @override
  bool get isCancelled => _token.isCancelled;

  @override
  void onCancel(void Function() handler) => _token.onCancel(handler);
}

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
Future<Float32List> decodeToPcm16kMono(
  Uint8List bytes, {
  AlignmentCancelToken? cancel,
  Duration? timeout,
}) async {
  if (cancel?.isCancelled ?? false) {
    throw const Pcm16kDecodeException('decode cancelled');
  }
  final inProcess = await Isolate.run(
    () => decodePcmWavTo16kMono(bytes),
    debugName: 'pcm16k-wav-decode',
  );
  if (cancel?.isCancelled ?? false) {
    throw const Pcm16kDecodeException('decode cancelled');
  }
  if (inProcess != null && inProcess.isNotEmpty) {
    return inProcess;
  }
  return _ffmpegFallback(bytes, cancel: cancel, timeout: timeout);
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
Future<Float32List> decodeFileToPcm16kMono(
  String pathOrUri, {
  AlignmentCancelToken? cancel,
  Duration? timeout,
}) async {
  if (cancel?.isCancelled ?? false) {
    throw const Pcm16kDecodeException('convert cancelled');
  }
  final input = await _validatedLocalInput(pathOrUri);
  final inProcess = await Isolate.run(
    () => decodeWavFileTo16kMono(input),
    debugName: 'pcm16k-file-decode',
  );
  if (cancel?.isCancelled ?? false) {
    throw const Pcm16kDecodeException('convert cancelled');
  }
  if (inProcess != null && inProcess.isNotEmpty) {
    return inProcess;
  }
  return _ffmpegConvertInputToPcm(
    input,
    failLabel: 'convert',
    cancel: cancel,
    timeout: timeout,
  );
}

/// Decode a time window of a local media file to 16 kHz mono Float32.
///
/// Uses **FFmpegKit** on Android / iOS / macOS. Windows and Linux run a CLI
/// `ffmpeg` (bundled next to the app, or on PATH).
Future<Float32List> decodeFileWindowToPcm16kMono({
  required String pathOrUri,
  required double startSeconds,
  required double durationSeconds,
  AlignmentCancelToken? cancel,
  Duration? timeout,
}) async {
  if (cancel?.isCancelled ?? false) {
    throw const Pcm16kDecodeException('window extract cancelled');
  }
  final input = await _validatedLocalInput(pathOrUri);
  final start = startSeconds < 0 ? 0.0 : startSeconds;
  final duration = durationSeconds <= 0 ? 0.05 : durationSeconds;
  return _ffmpegConvertInputToPcm(
    input,
    failLabel: 'window extract',
    tempPrefix: 'enjoy_pcm16k_win_',
    startSeconds: start,
    durationSeconds: duration,
    cancel: cancel,
    timeout: timeout,
  );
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

Future<Float32List> _ffmpegFallback(
  Uint8List bytes, {
  AlignmentCancelToken? cancel,
  Duration? timeout,
}) {
  return _withTempDir('enjoy_pcm16k_', (dir) async {
    final input = File('${dir.path}${Platform.pathSeparator}in.bin');
    await input.writeAsBytes(bytes, flush: true);
    return _ffmpegConvertInDir(
      dir: dir,
      input: input.path,
      failLabel: 'convert',
      cancel: cancel,
      timeout: timeout,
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
  AlignmentCancelToken? cancel,
  Duration? timeout,
}) {
  return _withTempDir(
    tempPrefix,
    (dir) => _ffmpegConvertInDir(
      dir: dir,
      input: input,
      failLabel: failLabel,
      startSeconds: startSeconds,
      durationSeconds: durationSeconds,
      cancel: cancel,
      timeout: timeout,
    ),
  );
}

Future<Float32List> _ffmpegConvertInDir({
  required Directory dir,
  required String input,
  required String failLabel,
  double? startSeconds,
  double? durationSeconds,
  AlignmentCancelToken? cancel,
  Duration? timeout,
}) async {
  final output = File('${dir.path}${Platform.pathSeparator}out.wav');
  await _runFfmpegToWav(
    input: input,
    outputPath: output.path,
    startSeconds: startSeconds,
    durationSeconds: durationSeconds,
    failLabel: failLabel,
    cancel: cancel,
    timeout: timeout,
  );
  if (cancel?.isCancelled ?? false) {
    throw Pcm16kDecodeException('ffmpeg $failLabel cancelled');
  }
  final outputPath = output.path;
  final decoded = await Isolate.run(
    () => decodeWavFileTo16kMono(outputPath),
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
  AlignmentCancelToken? cancel,
  Duration? timeout,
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
    cliBackend: FfmpegCliBackend.processStart,
    kitBackend: FfmpegKitBackend.async,
    timeout: timeout ?? kPcm16kDefaultTimeout,
    cancellation: cancel == null ? null : _AlignmentFfmpegCancellation(cancel),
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
