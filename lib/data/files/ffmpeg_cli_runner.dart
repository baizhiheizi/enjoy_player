part of 'ffmpeg_argv_runner.dart';

Future<FfmpegRunResult> _runCli({
  required String executable,
  required List<String> args,
  required String failLabel,
  required FfmpegCliBackend backend,
  FfmpegIsolatePrelude? isolatePrelude,
  Duration? timeout,
  FfmpegCancellation? cancellation,
  bool captureStdout = false,
}) {
  switch (backend) {
    case FfmpegCliBackend.processRun:
      return _runCliProcessRun(executable, args, failLabel);
    case FfmpegCliBackend.isolateRun:
      return _runCliIsolate(executable, args, failLabel, isolatePrelude);
    case FfmpegCliBackend.processStart:
      return _runCliProcessStart(
        executable: executable,
        args: args,
        failLabel: failLabel,
        timeout: timeout,
        cancellation: cancellation,
        captureStdout: captureStdout,
      );
  }
}

Future<FfmpegRunResult> _runCliProcessRun(
  String executable,
  List<String> args,
  String failLabel,
) async {
  try {
    final result = await Process.run(executable, args);
    final stderr = result.stderr is String ? result.stderr as String : '';
    if (result.exitCode == 0) {
      return FfmpegRunResult.success(exitCode: 0, stderr: stderr);
    }
    _log.fine('ffmpeg $failLabel failed (exit ${result.exitCode}): $stderr');
    return FfmpegRunResult(
      outcome: FfmpegOutcome.failed,
      exitCode: result.exitCode,
      stderr: stderr,
    );
  } on Object catch (e, st) {
    _log.fine('ffmpeg $failLabel spawn failed', e, st);
    return const FfmpegRunResult(outcome: FfmpegOutcome.failed);
  }
}

Future<FfmpegRunResult> _runCliIsolate(
  String executable,
  List<String> args,
  String failLabel,
  FfmpegIsolatePrelude? isolatePrelude,
) async {
  try {
    final run = await Isolate.run(
      () => _cliIsolateBody(
        _CliIsolateRequest(
          executable: executable,
          args: args,
          prelude: isolatePrelude,
        ),
      ),
      debugName: 'ffmpeg-argv',
    );
    if (run.exitCode == 0) {
      return FfmpegRunResult.success(
        exitCode: 0,
        stderr: run.stderr,
        extra: run.extra,
      );
    }
    _log.fine('ffmpeg $failLabel failed (exit ${run.exitCode}): ${run.stderr}');
    return FfmpegRunResult(
      outcome: FfmpegOutcome.failed,
      exitCode: run.exitCode,
      stderr: run.stderr,
      extra: run.extra,
    );
  } on Object catch (e, st) {
    _log.fine('ffmpeg $failLabel isolate run failed', e, st);
    return const FfmpegRunResult(outcome: FfmpegOutcome.failed);
  }
}

Future<FfmpegRunResult> _runCliProcessStart({
  required String executable,
  required List<String> args,
  required String failLabel,
  Duration? timeout,
  FfmpegCancellation? cancellation,
  bool captureStdout = false,
}) async {
  if (cancellation?.isCancelled ?? false) {
    return const FfmpegRunResult(outcome: FfmpegOutcome.cancelled);
  }
  final Process process;
  try {
    process = await Process.start(executable, args);
  } on Object catch (e, st) {
    _log.fine('ffmpeg $failLabel spawn failed', e, st);
    return const FfmpegRunResult(outcome: FfmpegOutcome.failed);
  }

  final stderrBuffer = BytesBuilder(copy: false);
  final stderrSub = process.stderr.listen(
    stderrBuffer.add,
    onError: (Object e) => _log.fine('ffmpeg $failLabel stderr read: $e'),
  );
  BytesBuilder? stdoutBuffer;
  StreamSubscription<List<int>>? stdoutSub;
  Future<void>? stdoutDone;
  if (captureStdout) {
    final builder = BytesBuilder(copy: false);
    stdoutBuffer = builder;
    stdoutSub = process.stdout.listen(
      builder.add,
      onError: (Object e) => _log.fine('ffmpeg $failLabel stdout read: $e'),
    );
    stdoutDone = stdoutSub.asFuture<void>();
  } else {
    unawaited(process.stdout.drain<void>());
  }

  cancellation?.onCancel(() {
    try {
      process.kill(ProcessSignal.sigterm);
    } on Object catch (e) {
      _log.fine('ffmpeg $failLabel kill failed', e);
    }
  });

  var didTimeout = false;
  final exitCode = await process.exitCode.timeout(
    timeout ?? kFfmpegDefaultTimeout,
    onTimeout: () {
      didTimeout = true;
      try {
        process.kill(ProcessSignal.sigkill);
      } on Object catch (e, st) {
        _log.fine('ffmpeg $failLabel sigkill failed', e, st);
      }
      return -1;
    },
  );
  if (didTimeout) {
    await stderrSub.cancel();
    await stdoutSub?.cancel();
    _log.fine('ffmpeg $failLabel timed out');
    return const FfmpegRunResult(outcome: FfmpegOutcome.timedOut);
  }
  if (cancellation?.isCancelled ?? false) {
    await stderrSub.cancel();
    await stdoutSub?.cancel();
    return const FfmpegRunResult(outcome: FfmpegOutcome.cancelled);
  }
  if (stdoutDone != null) {
    await stdoutDone.timeout(const Duration(seconds: 2), onTimeout: () {});
  }
  await stderrSub.cancel();
  await stdoutSub?.cancel();

  final stderr = systemEncoding.decode(stderrBuffer.takeBytes());
  if (exitCode != 0) {
    _log.fine('ffmpeg $failLabel failed (exit $exitCode): $stderr');
    return FfmpegRunResult(
      outcome: FfmpegOutcome.failed,
      exitCode: exitCode,
      stderr: stderr,
    );
  }
  return FfmpegRunResult.success(
    exitCode: exitCode,
    stderr: stderr,
    stdoutBytes: stdoutBuffer?.takeBytes(),
  );
}

final class _CliIsolateRequest {
  const _CliIsolateRequest({
    required this.executable,
    required this.args,
    this.prelude,
  });

  final String executable;
  final List<String> args;
  final FfmpegIsolatePrelude? prelude;
}

final class _CliIsolateOutcome {
  const _CliIsolateOutcome({
    required this.exitCode,
    required this.stderr,
    this.extra,
  });

  final int exitCode;
  final String stderr;
  final Object? extra;
}

Future<_CliIsolateOutcome> _cliIsolateBody(_CliIsolateRequest request) async {
  final extra = await request.prelude?.call();
  final result = await Process.run(request.executable, request.args);
  return _CliIsolateOutcome(
    exitCode: result.exitCode,
    stderr: result.stderr is String ? result.stderr as String : '',
    extra: extra,
  );
}
