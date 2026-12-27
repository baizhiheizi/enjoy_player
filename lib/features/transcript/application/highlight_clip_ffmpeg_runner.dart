/// FFmpeg extraction and concatenation for multi-segment highlight clips.
library;

import 'dart:io';

import 'package:enjoy_player/data/files/ffmpeg_argv_runner.dart';
import 'package:enjoy_player/features/transcript/application/highlight_clip_rebase.dart';
import 'package:path/path.dart' as p;

const Duration kHighlightClipFfmpegTimeout = Duration(seconds: 120);

enum HighlightClipExportFailureReason {
  invalidInput,
  sourceMissing,
  ffmpegMissing,
  ffmpegFailed,
  timeout,
  emptyOutput,
  signInRequired,
}

class HighlightClipExportException implements Exception {
  const HighlightClipExportException(this.reason, [this.message = '']);

  final HighlightClipExportFailureReason reason;
  final String message;

  @override
  String toString() =>
      'HighlightClipExportException($reason'
      '${message.isEmpty ? '' : ': $message'})';
}

final class HighlightClipFfmpegRequest {
  const HighlightClipFfmpegRequest({
    required this.inputPath,
    required this.outputPath,
    required this.workDirPath,
    required this.ranges,
  });

  final String inputPath;
  final String outputPath;
  final String workDirPath;
  final List<ClipAudioRange> ranges;
}

typedef HighlightClipFfmpegStep =
    Future<FfmpegRunResult> Function({
      required List<String> args,
      required String failLabel,
      required String outputPath,
      Duration? timeout,
    });

List<String> buildHighlightSegmentArgs({
  required String inputPath,
  required String outputPath,
  required ClipAudioRange range,
}) {
  final startSeconds = range.startMs / 1000.0;
  final durationSeconds = range.durationMs / 1000.0;
  return [
    '-nostdin',
    '-hide_banner',
    '-loglevel',
    'error',
    '-y',
    '-ss',
    startSeconds.toStringAsFixed(4),
    ...ffmpegNetworkProtocolArgs(inputPath),
    '-i',
    inputPath,
    '-t',
    durationSeconds.toStringAsFixed(4),
    '-vn',
    '-c:a',
    'aac',
    '-ar',
    '44100',
    '-ac',
    '2',
    '-b:a',
    '128k',
    '-movflags',
    '+faststart',
    '-f',
    'ipod',
    outputPath,
  ];
}

List<String> buildHighlightConcatArgs({
  required String listFilePath,
  required String outputPath,
}) {
  return [
    '-nostdin',
    '-hide_banner',
    '-loglevel',
    'error',
    '-y',
    '-f',
    'concat',
    '-safe',
    '0',
    '-i',
    listFilePath,
    '-c',
    'copy',
    '-movflags',
    '+faststart',
    '-f',
    'ipod',
    outputPath,
  ];
}

String buildHighlightConcatListContent(List<String> segmentPaths) {
  final buffer = StringBuffer();
  for (final path in segmentPaths) {
    final normalized = path.replaceAll('\\', '/').replaceAll("'", r"'\''");
    buffer.writeln("file '$normalized'");
  }
  return buffer.toString();
}

Future<FfmpegRunResult> _defaultFfmpegStep({
  required List<String> args,
  required String failLabel,
  required String outputPath,
  Duration? timeout,
}) => runFfmpegArgv(
  args: args,
  failLabel: failLabel,
  cliBackend: FfmpegCliBackend.processStart,
  kitBackend: FfmpegKitBackend.async,
  timeout: timeout ?? kHighlightClipFfmpegTimeout,
  outputPath: outputPath,
);

/// Extracts [request.ranges] from [request.inputPath] and writes the joined
/// `.m4a` clip to [request.outputPath].
Future<String> runHighlightClipFfmpeg(
  HighlightClipFfmpegRequest request, {
  Duration? timeout,
  HighlightClipFfmpegStep runStep = _defaultFfmpegStep,
}) async {
  if (request.inputPath.trim().isEmpty ||
      request.outputPath.trim().isEmpty ||
      request.ranges.isEmpty) {
    throw const HighlightClipExportException(
      HighlightClipExportFailureReason.invalidInput,
    );
  }
  if (!isNetworkMediaInput(request.inputPath) &&
      !await File(request.inputPath).exists()) {
    throw const HighlightClipExportException(
      HighlightClipExportFailureReason.sourceMissing,
    );
  }

  if (request.ranges.length == 1) {
    final result = await runStep(
      args: buildHighlightSegmentArgs(
        inputPath: request.inputPath,
        outputPath: request.outputPath,
        range: request.ranges.first,
      ),
      failLabel: 'highlight clip segment',
      outputPath: request.outputPath,
      timeout: timeout,
    );
    _throwOnFailure(result);
    return _requireNonEmptyOutput(request.outputPath);
  }

  final segmentPaths = <String>[];
  for (var i = 0; i < request.ranges.length; i++) {
    final segmentPath = p.join(request.workDirPath, 'seg_$i.m4a');
    final result = await runStep(
      args: buildHighlightSegmentArgs(
        inputPath: request.inputPath,
        outputPath: segmentPath,
        range: request.ranges[i],
      ),
      failLabel: 'highlight clip segment $i',
      outputPath: segmentPath,
      timeout: timeout,
    );
    _throwOnFailure(result);
    segmentPaths.add(segmentPath);
  }

  final listFilePath = p.join(request.workDirPath, 'concat.txt');
  await File(
    listFilePath,
  ).writeAsString(buildHighlightConcatListContent(segmentPaths), flush: true);
  final concatResult = await runStep(
    args: buildHighlightConcatArgs(
      listFilePath: listFilePath,
      outputPath: request.outputPath,
    ),
    failLabel: 'highlight clip concat',
    outputPath: request.outputPath,
    timeout: timeout,
  );
  _throwOnFailure(concatResult);
  return _requireNonEmptyOutput(request.outputPath);
}

void _throwOnFailure(FfmpegRunResult result) {
  switch (result.outcome) {
    case FfmpegOutcome.success:
      return;
    case FfmpegOutcome.unavailable:
      throw const HighlightClipExportException(
        HighlightClipExportFailureReason.ffmpegMissing,
      );
    case FfmpegOutcome.timedOut:
      throw const HighlightClipExportException(
        HighlightClipExportFailureReason.timeout,
      );
    case FfmpegOutcome.failed:
    case FfmpegOutcome.cancelled:
      throw HighlightClipExportException(
        HighlightClipExportFailureReason.ffmpegFailed,
        result.exitCode == null ? '' : 'exit ${result.exitCode}',
      );
  }
}

Future<String> _requireNonEmptyOutput(String outputPath) async {
  final output = File(outputPath);
  if (!await output.exists() || await output.length() == 0) {
    throw const HighlightClipExportException(
      HighlightClipExportFailureReason.emptyOutput,
    );
  }
  return outputPath;
}
