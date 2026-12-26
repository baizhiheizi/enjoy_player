/// Extract audio bytes suitable for [AsrService.transcribe] from a
/// local media source.
///
/// * Audio-only sources ([MediaKind.audio]) are read directly — the
///   bytes are passed to the recognition service unchanged.
/// * Video sources ([MediaKind.video]) go through FFmpeg: the audio
///   track is extracted to a temporary 16 kHz mono 16-bit PCM WAV
///   (the format the Azure Speech SDK accepts). On Windows / Linux the
///   invocation runs in a worker isolate so a long re-encode does
///   not block the UI thread (mirrors `azure_assessment_wav_normalizer`).
///
/// Errors are mapped to a single [AsrAudioExtractionException] with a
/// machine-readable [AsrAudioExtractionFailureReason] — the controller
/// maps each reason to a localized ARB key (see `asr_failure_messages.dart`).
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/data/files/ffmpeg_argv_runner.dart';
import 'package:enjoy_player/data/files/ffmpeg_media_probe.dart';
import 'package:enjoy_player/features/asr/domain/asr_audio_extraction_failure.dart';
import 'package:enjoy_player/features/library/domain/media.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:uuid/uuid.dart';

export 'package:enjoy_player/features/library/domain/media.dart' show MediaKind;

part 'asr_audio_extractor.g.dart';

final class AsrExtractedAudio {
  const AsrExtractedAudio({
    required this.filePath,
    required this.byteLength,
    this.deleteAfterUse = false,
  });

  final String filePath;
  final int byteLength;
  final bool deleteAfterUse;

  Future<void> cleanup() async {
    if (!deleteAfterUse) return;
    try {
      final f = File(filePath);
      if (await f.exists()) await f.delete();
    } on Object catch (e, st) {
      logNamed(
        'AsrAudioExtractor',
      ).warning('cleanup failed for $filePath', e, st);
    }
  }
}

/// Extracts ASR-ready audio from a local audio or video media source.
class AsrAudioExtractor {
  const AsrAudioExtractor();

  static const int _maxBytesDefault = 500 * 1024 * 1024;

  /// Throws [AsrAudioExtractionException] on every failure mode listed
  /// in [AsrAudioExtractionFailureReason].
  Future<AsrExtractedAudio> extractAudioFile({
    required String mediaSourceUri,
    required MediaKind kind,
    void Function(double progress)? onProgress,
    int maxBytes = _maxBytesDefault,
  }) async {
    if (mediaSourceUri.trim().isEmpty) {
      throw AsrAudioExtractionException(
        AsrAudioExtractionFailureReason.unsupportedSource,
        'Empty media source URI',
      );
    }
    final input = FfmpegMediaProbe.mediaInputForFfmpeg(mediaSourceUri);

    if (kind == MediaKind.audio) {
      final size = await _validateInputFile(input, maxBytes, label: 'Audio');
      return AsrExtractedAudio(filePath: input, byteLength: size);
    }

    return _extractToFileFromVideo(
      input: input,
      onProgress: onProgress,
      maxBytes: maxBytes,
    );
  }

  /// Throws [AsrAudioExtractionException] on every failure mode listed
  /// in [AsrAudioExtractionFailureReason].
  Future<Uint8List> extractAudio({
    required String mediaSourceUri,
    required MediaKind kind,
    void Function(double progress)? onProgress,
    int maxBytes = _maxBytesDefault,
  }) async {
    final extracted = await extractAudioFile(
      mediaSourceUri: mediaSourceUri,
      kind: kind,
      onProgress: onProgress,
      maxBytes: maxBytes,
    );
    try {
      return await File(extracted.filePath).readAsBytes();
    } finally {
      await extracted.cleanup();
    }
  }

  Future<int> _validateInputFile(
    String input,
    int maxBytes, {
    required String label,
  }) async {
    final file = File(input);
    if (!await file.exists()) {
      throw AsrAudioExtractionException(
        AsrAudioExtractionFailureReason.unsupportedSource,
        '$label file does not exist: $input',
      );
    }
    final size = await file.length();
    if (size > maxBytes) {
      throw AsrAudioExtractionException(
        AsrAudioExtractionFailureReason.fileTooLarge,
        '$label file is $size bytes (max $maxBytes)',
      );
    }
    return size;
  }

  Future<AsrExtractedAudio> _extractToFileFromVideo({
    required String input,
    required void Function(double progress)? onProgress,
    required int maxBytes,
  }) async {
    await _validateInputFile(input, maxBytes, label: 'Video');

    onProgress?.call(0.0);

    final dir = await getTemporaryDirectory();
    final outputPath = p.join(dir.path, 'asr_${const Uuid().v4()}.wav');
    var keepOutput = false;
    try {
      final ok = await _runExtract(
        input: input,
        outputWav: outputPath,
        onProgress: onProgress,
      );
      if (!ok) {
        throw AsrAudioExtractionException(
          AsrAudioExtractionFailureReason.ffmpegFailed,
          'FFmpeg extract failed for $input',
        );
      }
      final out = File(outputPath);
      if (!await out.exists()) {
        throw AsrAudioExtractionException(
          AsrAudioExtractionFailureReason.noAudioTrack,
          'Extracted audio is empty or missing',
        );
      }
      final extractedSize = await out.length();
      if (extractedSize < 100) {
        throw AsrAudioExtractionException(
          AsrAudioExtractionFailureReason.noAudioTrack,
          'Extracted audio is empty or missing',
        );
      }
      if (extractedSize > maxBytes) {
        throw AsrAudioExtractionException(
          AsrAudioExtractionFailureReason.fileTooLarge,
          'Extracted audio is $extractedSize bytes (max $maxBytes)',
        );
      }
      onProgress?.call(1.0);
      keepOutput = true;
      return AsrExtractedAudio(
        filePath: outputPath,
        byteLength: extractedSize,
        deleteAfterUse: true,
      );
    } finally {
      if (!keepOutput) {
        try {
          final f = File(outputPath);
          if (await f.exists()) await f.delete();
        } on Object catch (e, st) {
          logNamed(
            'AsrAudioExtractor',
          ).warning('cleanup failed for $outputPath', e, st);
        }
      }
    }
  }

  Future<bool> _runExtract({
    required String input,
    required String outputWav,
    required void Function(double progress)? onProgress,
  }) async {
    final bool usesKit = !FfmpegMediaProbe.usesFfmpegCli;
    if (usesKit) onProgress?.call(0.1);
    final result = await runFfmpegArgv(
      args: _extractArgs(input: input, outputWav: outputWav),
      failLabel: 'asr extract',
      cliBackend: FfmpegCliBackend.isolateRun,
      outputPath: outputWav,
    );
    if (usesKit) onProgress?.call(0.9);
    switch (result.outcome) {
      case FfmpegOutcome.success:
        return true;
      case FfmpegOutcome.unavailable:
        throw AsrAudioExtractionException(
          AsrAudioExtractionFailureReason.ffmpegUnavailable,
          'ffmpeg not available',
        );
      case FfmpegOutcome.failed:
      case FfmpegOutcome.cancelled:
      case FfmpegOutcome.timedOut:
        return false;
    }
  }
}

List<String> _extractArgs({required String input, required String outputWav}) =>
    <String>[
      '-nostdin',
      '-hide_banner',
      '-loglevel',
      'error',
      '-y',
      '-i',
      input,
      '-vn',
      '-af',
      'aformat=sample_fmts=s16:channel_layouts=mono',
      '-ar',
      '16000',
      '-ac',
      '1',
      '-c:a',
      'pcm_s16le',
      outputWav,
    ];

/// Singleton extractor (cheap; no state).
@Riverpod(keepAlive: true)
AsrAudioExtractor asrAudioExtractor(Ref ref) => const AsrAudioExtractor();
