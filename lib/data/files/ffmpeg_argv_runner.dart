/// One FFmpeg invocation shared by every feature that shells out to FFmpeg.
library;

import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/data/files/ffmpeg_media_probe.dart';
import 'package:ffmpeg_kit_flutter_new/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new/ffmpeg_session.dart';
import 'package:ffmpeg_kit_flutter_new/return_code.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart';

export 'package:enjoy_player/data/files/ffmpeg_media_probe.dart'
    show
        ffmpegNetworkProtocolArgs,
        isNetworkMediaInput,
        kFfmpegNetworkProtocolWhitelist;

part 'ffmpeg_cli_runner.dart';
part 'ffmpeg_kit_runner.dart';

final _log = logNamed('data.ffmpeg_argv_runner');

/// The wall-clock budget a run gets when the caller does not pick one.
const Duration kFfmpegDefaultTimeout = Duration(seconds: 30);

/// Why an FFmpeg invocation ended the way it did.
enum FfmpegOutcome {
  /// The encode finished with exit code 0 / `ReturnCode.isSuccess`.
  success,

  /// The encode ran but reported a non-zero exit code.
  failed,

  /// No backend was available: no CLI binary, or FFmpegKit not registered.
  unavailable,

  /// The run was cancelled before the encode finished.
  cancelled,

  /// The encode exceeded its wall-clock budget.
  timedOut,
}

/// How the CLI backend spawns the FFmpeg binary.
enum FfmpegCliBackend {
  /// `Process.run` on the calling isolate.
  processRun,

  /// `Process.run` inside a worker isolate, off the UI isolate.
  isolateRun,

  /// `Process.start`, so a cancel or a timeout can kill the process.
  processStart,
}

/// How the FFmpegKit backend runs the encode.
enum FfmpegKitBackend {
  /// `FFmpegKit.executeWithArguments` + `getReturnCode`.
  sync,

  /// `FFmpegKit.executeWithArgumentsAsync`, whose session id allows a real
  /// cancel of the running encode.
  async,
}

/// Cooperative cancellation for a running FFmpeg invocation.
abstract interface class FfmpegCancellation {
  /// Whether the run has been cancelled.
  bool get isCancelled;

  /// Registers [handler] to run when the run is cancelled.
  void onCancel(void Function() handler);
}

/// Work to run inside the worker isolate before the CLI spawn; its result
/// rides back with the run.
typedef FfmpegIsolatePrelude = Future<Object?> Function();

/// The outcome of one FFmpeg invocation.
final class FfmpegRunResult {
  const FfmpegRunResult({
    required this.outcome,
    this.exitCode,
    this.stderr,
    this.stdoutBytes,
    this.extra,
  });

  const FfmpegRunResult.success({
    this.exitCode = 0,
    this.stderr,
    this.stdoutBytes,
    this.extra,
  }) : outcome = FfmpegOutcome.success;

  final FfmpegOutcome outcome;

  /// The process exit code, when the backend reports one.
  final int? exitCode;

  /// The backend's error output, when it reports any.
  final String? stderr;

  /// Raw binary stdout captured when `captureStdout` is enabled on
  /// [FfmpegCliBackend.processStart].
  final Uint8List? stdoutBytes;

  /// Whatever the caller's isolate prelude returned.
  final Object? extra;

  /// Whether the encode succeeded.
  bool get succeeded => outcome == FfmpegOutcome.success;
}

/// Runs [args] through the platform-appropriate FFmpeg backend.
///
/// Windows and Linux run the CLI binary resolved by
/// [FfmpegMediaProbe.resolveFfmpegExecutable]; Android, iOS and macOS run
/// FFmpegKit. Every caller shares this dispatch, so FFmpeg availability is
/// decided in exactly one place.
///
/// [isolatePrelude] runs before the encode, in a worker isolate. On the
/// [FfmpegCliBackend.isolateRun] backend it shares the encode's worker
/// isolate instead, so a caller that scans an input file pays for one isolate
/// spawn rather than two.
///
/// [outputPath], when given, is deleted after a run that did not succeed, so
/// a failed encode never leaves a half-written file behind.
Future<FfmpegRunResult> runFfmpegArgv({
  required List<String> args,
  required String failLabel,
  FfmpegCliBackend cliBackend = FfmpegCliBackend.processRun,
  FfmpegKitBackend kitBackend = FfmpegKitBackend.sync,
  FfmpegIsolatePrelude? isolatePrelude,
  Duration? timeout,
  FfmpegCancellation? cancellation,
  String? outputPath,
  bool captureStdout = false,
}) async {
  if (cancellation?.isCancelled ?? false) {
    return const FfmpegRunResult(outcome: FfmpegOutcome.cancelled);
  }

  final bool usesCli = FfmpegMediaProbe.usesFfmpegCli;
  final String? executable = usesCli
      ? await FfmpegMediaProbe.resolveFfmpegExecutable()
      : null;
  if (usesCli && executable == null) {
    _log.fine('ffmpeg $failLabel: no ffmpeg CLI found');
    return _finish(
      const FfmpegRunResult(outcome: FfmpegOutcome.unavailable),
      outputPath: outputPath,
    );
  }

  final bool sharesEncodeIsolate =
      usesCli && cliBackend == FfmpegCliBackend.isolateRun;
  Object? extra;
  if (isolatePrelude != null && !sharesEncodeIsolate) {
    try {
      extra = await Isolate.run(isolatePrelude, debugName: 'ffmpeg-prelude');
    } on Object catch (e, st) {
      _log.fine('ffmpeg $failLabel prelude failed', e, st);
    }
  }

  final FfmpegRunResult raw;
  if (usesCli) {
    raw = await _runCli(
      executable: executable!,
      args: args,
      failLabel: failLabel,
      backend: cliBackend,
      isolatePrelude: sharesEncodeIsolate ? isolatePrelude : null,
      timeout: timeout,
      cancellation: cancellation,
      captureStdout: captureStdout,
    );
  } else {
    raw = await _runKit(
      args: args,
      failLabel: failLabel,
      backend: kitBackend,
      timeout: timeout,
      cancellation: cancellation,
    );
  }

  final result = raw.extra != null
      ? raw
      : FfmpegRunResult(
          outcome: raw.outcome,
          exitCode: raw.exitCode,
          stderr: raw.stderr,
          stdoutBytes: raw.stdoutBytes,
          extra: extra,
        );
  return _finish(result, outputPath: outputPath);
}

Future<FfmpegRunResult> _finish(
  FfmpegRunResult result, {
  required String? outputPath,
}) async {
  if (!result.succeeded &&
      result.outcome != FfmpegOutcome.unavailable &&
      outputPath != null) {
    await _deleteIfExists(outputPath);
  }
  return result;
}

Future<void> _deleteIfExists(String path) async {
  try {
    final file = File(path);
    if (await file.exists()) await file.delete();
  } on Object catch (e, st) {
    _log.fine('failed to delete temp output $path', e, st);
  }
}
