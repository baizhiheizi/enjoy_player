part of 'ffmpeg_argv_runner.dart';

/// Runs [args] through FFmpegKit's cancellable async session API with an
/// explicit wall-clock [timeout].
Future<FfmpegRunResult> runFfmpegKitAsync({
  required List<String> args,
  required String failLabel,
  Duration? timeout,
  FfmpegCancellation? cancellation,
}) => _runKitAsync(
  args: args,
  failLabel: failLabel,
  timeout: timeout,
  cancellation: cancellation,
);

Future<FfmpegRunResult> _runKit({
  required List<String> args,
  required String failLabel,
  required FfmpegKitBackend backend,
  Duration? timeout,
  FfmpegCancellation? cancellation,
}) {
  switch (backend) {
    case FfmpegKitBackend.sync:
      return _runKitSync(args, failLabel);
    case FfmpegKitBackend.async:
      return _runKitAsync(
        args: args,
        failLabel: failLabel,
        timeout: timeout,
        cancellation: cancellation,
      );
  }
}

Future<FfmpegRunResult> _runKitSync(List<String> args, String failLabel) async {
  try {
    final session = await FFmpegKit.executeWithArguments(args);
    final code = await session.getReturnCode();
    if (ReturnCode.isSuccess(code)) {
      return FfmpegRunResult.success(exitCode: code?.getValue());
    }
    final output = await session.getOutput();
    _log.fine('ffmpeg $failLabel failed: $output');
    return FfmpegRunResult(
      outcome: FfmpegOutcome.failed,
      exitCode: code?.getValue(),
      stderr: output,
    );
  } on MissingPluginException catch (e, st) {
    _log.fine('ffmpeg $failLabel: FFmpegKit not registered', e, st);
    return const FfmpegRunResult(outcome: FfmpegOutcome.unavailable);
  }
}

Future<FfmpegRunResult> _runKitAsync({
  required List<String> args,
  required String failLabel,
  Duration? timeout,
  FfmpegCancellation? cancellation,
}) async {
  if (cancellation?.isCancelled ?? false) {
    return const FfmpegRunResult(outcome: FfmpegOutcome.cancelled);
  }

  final completer = Completer<FfmpegRunResult>();
  final FFmpegSession session;
  try {
    session = await FFmpegKit.executeWithArgumentsAsync(args, (s) async {
      if (completer.isCompleted) return;
      final code = await s.getReturnCode();
      if (ReturnCode.isSuccess(code)) {
        completer.complete(FfmpegRunResult.success(exitCode: code?.getValue()));
        return;
      }
      String? detail;
      try {
        detail = await s.getOutput();
      } on Object catch (e, st) {
        _log.fine('ffmpeg $failLabel getOutput failed', e, st);
      }
      completer.complete(
        FfmpegRunResult(
          outcome: FfmpegOutcome.failed,
          exitCode: code?.getValue(),
          stderr: detail,
        ),
      );
    });
  } on MissingPluginException catch (e, st) {
    _log.fine('ffmpeg $failLabel: FFmpegKit not registered', e, st);
    return const FfmpegRunResult(outcome: FfmpegOutcome.unavailable);
  }

  final sessionId = session.getSessionId();
  if (sessionId != null) {
    cancellation?.onCancel(() {
      if (completer.isCompleted) return;
      unawaited(_cancelKitSession(sessionId));
      completer.complete(
        const FfmpegRunResult(outcome: FfmpegOutcome.cancelled),
      );
    });
  }

  try {
    return await completer.future.timeout(
      timeout ?? kFfmpegDefaultTimeout,
      onTimeout: () {
        if (sessionId != null) {
          unawaited(_cancelKitSession(sessionId));
        }
        _log.fine('ffmpeg $failLabel timed out');
        return const FfmpegRunResult(outcome: FfmpegOutcome.timedOut);
      },
    );
  } on Object catch (e, st) {
    _log.fine('ffmpeg $failLabel failed', e, st);
    return const FfmpegRunResult(outcome: FfmpegOutcome.failed);
  }
}

Future<void> _cancelKitSession(int sessionId) async {
  try {
    await FFmpegKit.cancel(sessionId);
  } on Object catch (e, st) {
    _log.fine('ffmpeg kit cancel failed', e, st);
  }
}
