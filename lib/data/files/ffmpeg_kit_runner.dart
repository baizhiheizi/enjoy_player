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

/// Test seam exercising async FFmpegKit completion, cancellation, and timeout
/// races with controllable session hooks.
@visibleForTesting
Future<FfmpegRunResult> runFfmpegKitAsyncWithHooksForTest({
  required Future<int?> Function(
    void Function(
      Future<ReturnCode?> Function() readReturnCode,
      Future<String?> Function() readOutput,
    )
    onComplete,
  )
  executeAsync,
  required Future<void> Function(int sessionId) cancelSession,
  required String failLabel,
  Duration? timeout,
  FfmpegCancellation? cancellation,
}) => _runKitAsyncWithHooks(
  executeAsync: executeAsync,
  cancelSession: cancelSession,
  failLabel: failLabel,
  timeout: timeout,
  cancellation: cancellation,
);

Future<FfmpegRunResult> _runKitAsync({
  required List<String> args,
  required String failLabel,
  Duration? timeout,
  FfmpegCancellation? cancellation,
}) => _runKitAsyncWithHooks(
  executeAsync: (onComplete) async {
    final FFmpegSession session = await FFmpegKit.executeWithArgumentsAsync(
      args,
      (s) => onComplete(s.getReturnCode, s.getOutput),
    );
    return session.getSessionId();
  },
  cancelSession: _cancelKitSession,
  failLabel: failLabel,
  timeout: timeout,
  cancellation: cancellation,
);

Future<FfmpegRunResult> _runKitAsyncWithHooks({
  required Future<int?> Function(
    void Function(
      Future<ReturnCode?> Function() readReturnCode,
      Future<String?> Function() readOutput,
    )
    onComplete,
  )
  executeAsync,
  required Future<void> Function(int sessionId) cancelSession,
  required String failLabel,
  Duration? timeout,
  FfmpegCancellation? cancellation,
}) async {
  if (cancellation?.isCancelled ?? false) {
    return const FfmpegRunResult(outcome: FfmpegOutcome.cancelled);
  }

  final completer = Completer<FfmpegRunResult>();
  int? sessionId;
  var cancelRequested = false;

  void completeOnce(FfmpegRunResult result) {
    if (!completer.isCompleted) {
      completer.complete(result);
    }
  }

  void abortSession(FfmpegRunResult outcome) {
    if (completer.isCompleted) return;
    cancelRequested = true;
    final id = sessionId;
    if (id != null) {
      unawaited(cancelSession(id));
    }
    completeOnce(outcome);
  }

  // Arm cancellation and timeout before launching executeAsync so a stalled
  // platform launch still respects the budget and cancels any late session id.
  cancellation?.onCancel(() {
    abortSession(const FfmpegRunResult(outcome: FfmpegOutcome.cancelled));
  });
  final timer = Timer(timeout ?? kFfmpegDefaultTimeout, () {
    _log.fine('ffmpeg $failLabel timed out');
    abortSession(const FfmpegRunResult(outcome: FfmpegOutcome.timedOut));
  });

  unawaited(() async {
    try {
      final launchedId = await executeAsync((readReturnCode, readOutput) {
        if (completer.isCompleted) return;
        unawaited(() async {
          ReturnCode? code;
          try {
            code = await readReturnCode();
          } on Object catch (e, st) {
            _log.fine('ffmpeg $failLabel getReturnCode failed', e, st);
            completeOnce(const FfmpegRunResult(outcome: FfmpegOutcome.failed));
            return;
          }
          if (completer.isCompleted) return;
          if (ReturnCode.isSuccess(code)) {
            completeOnce(FfmpegRunResult.success(exitCode: code?.getValue()));
            return;
          }
          String? detail;
          try {
            detail = await readOutput();
          } on Object catch (e, st) {
            _log.fine('ffmpeg $failLabel getOutput failed', e, st);
          }
          completeOnce(
            FfmpegRunResult(
              outcome: FfmpegOutcome.failed,
              exitCode: code?.getValue(),
              stderr: detail,
            ),
          );
        }());
      });
      sessionId = launchedId;
      if (cancelRequested && launchedId != null) {
        unawaited(cancelSession(launchedId));
      }
    } on MissingPluginException catch (e, st) {
      _log.fine('ffmpeg $failLabel: FFmpegKit not registered', e, st);
      completeOnce(const FfmpegRunResult(outcome: FfmpegOutcome.unavailable));
    } on Object catch (e, st) {
      _log.fine('ffmpeg $failLabel failed', e, st);
      completeOnce(const FfmpegRunResult(outcome: FfmpegOutcome.failed));
    }
  }());

  try {
    return await completer.future;
  } finally {
    timer.cancel();
  }
}

Future<void> _cancelKitSession(int sessionId) async {
  try {
    await FFmpegKit.cancel(sessionId);
  } on Object catch (e, st) {
    _log.fine('ffmpeg kit cancel failed', e, st);
  }
}
