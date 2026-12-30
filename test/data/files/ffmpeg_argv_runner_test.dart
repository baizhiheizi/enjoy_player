import 'dart:async';
import 'dart:io';

import 'package:ffmpeg_kit_flutter_new/return_code.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:enjoy_player/data/files/ffmpeg_argv_runner.dart';
import 'package:enjoy_player/data/files/ffmpeg_media_probe.dart';
import '../../helpers/temp_dir_cleanup.dart';

const String _stubScript = r'''#!/bin/sh
case "$1" in
  -fail) echo "stub failure" >&2; exit 3 ;;
  -sleep) sleep 30 ;;
esac
exit 0
''';

const String _stubBatchScript =
    '@echo off\r\n'
    'if "%~1"=="-fail" (\r\n'
    '  echo stub failure 1>&2\r\n'
    '  exit /b 3\r\n'
    ')\r\n'
    'if "%~1"=="-sleep" (\r\n'
    '  ping -n 31 127.0.0.1 >nul\r\n'
    '  exit /b 0\r\n'
    ')\r\n'
    'exit /b 0\r\n';

void main() {
  group('runFfmpegArgv', () {
    late Directory temp;
    late File stub;

    setUp(() {
      temp = Directory.systemTemp.createTempSync('ffmpeg_runner_test_');
      stub = _writeStub(temp);
      FfmpegMediaProbe.debugExecutableOverride = stub.path;
    });

    tearDown(() {
      FfmpegMediaProbe.debugExecutableOverride = null;
      FfmpegMediaProbe.debugForceUnavailable = false;
      deleteTempDir(temp);
    });

    test('reports success for a zero exit code', () async {
      final result = await runFfmpegArgv(
        args: <String>['-version'],
        failLabel: 'probe',
      );
      expect(result.outcome, FfmpegOutcome.success);
      expect(result.succeeded, isTrue);
      expect(result.exitCode, 0);
    });

    test('reports failure for a non-zero exit code', () async {
      final result = await runFfmpegArgv(
        args: <String>['-fail'],
        failLabel: 'probe',
      );
      expect(result.outcome, FfmpegOutcome.failed);
      expect(result.succeeded, isFalse);
      expect(result.exitCode, 3);
      expect(result.stderr, contains('stub failure'));
    });

    test('runs the isolate prelude inside the encode isolate', () async {
      final result = await runFfmpegArgv(
        args: <String>['-version'],
        failLabel: 'probe',
        cliBackend: FfmpegCliBackend.isolateRun,
        isolatePrelude: () async => 'prelude-value',
      );
      expect(result.outcome, FfmpegOutcome.success);
      expect(result.extra, 'prelude-value');
    });

    test('runs the isolate prelude on the non-isolate backends too', () async {
      final result = await runFfmpegArgv(
        args: <String>['-version'],
        failLabel: 'probe',
        isolatePrelude: () async => 'prelude-value',
      );
      expect(result.outcome, FfmpegOutcome.success);
      expect(result.extra, 'prelude-value');
    });

    test('deletes the output file after a failed run', () async {
      final output = File('${temp.path}/out.wav')..writeAsStringSync('partial');
      final result = await runFfmpegArgv(
        args: <String>['-fail', output.path],
        failLabel: 'probe',
        outputPath: output.path,
      );
      expect(result.outcome, FfmpegOutcome.failed);
      expect(output.existsSync(), isFalse);
    });

    test('keeps the output file after a successful run', () async {
      final output = File('${temp.path}/out.txt')..writeAsStringSync('kept');
      final result = await runFfmpegArgv(
        args: <String>['-version'],
        failLabel: 'probe',
        outputPath: output.path,
      );
      expect(result.outcome, FfmpegOutcome.success);
      expect(output.existsSync(), isTrue);
    });

    test(
      'keeps a pre-existing output file when ffmpeg is unavailable',
      () async {
        FfmpegMediaProbe.debugForceUnavailable = true;
        final output = File('${temp.path}/cached.jpg')
          ..writeAsStringSync('cached');
        final result = await runFfmpegArgv(
          args: <String>['-version'],
          failLabel: 'probe',
          outputPath: output.path,
        );
        expect(result.outcome, FfmpegOutcome.unavailable);
        expect(output.existsSync(), isTrue);
      },
    );

    test(
      'cancels before spawning when the token is already cancelled',
      () async {
        final token = _Token();
        token.cancel();
        final result = await runFfmpegArgv(
          args: <String>['-version'],
          failLabel: 'probe',
          cancellation: token,
        );
        expect(result.outcome, FfmpegOutcome.cancelled);
      },
    );

    test('cancels a running process', () async {
      final token = _Token();
      final future = runFfmpegArgv(
        args: <String>['-sleep'],
        failLabel: 'probe',
        cliBackend: FfmpegCliBackend.processStart,
        timeout: const Duration(seconds: 30),
        cancellation: token,
      );
      token.cancel();
      final result = await future;
      expect(result.outcome, FfmpegOutcome.cancelled);
    });

    test('times a run out', () async {
      final result = await runFfmpegArgv(
        args: <String>['-sleep'],
        failLabel: 'probe',
        cliBackend: FfmpegCliBackend.processStart,
        timeout: const Duration(milliseconds: 300),
      );
      expect(result.outcome, FfmpegOutcome.timedOut);
    });
  }, skip: !FfmpegMediaProbe.usesFfmpegCli ? 'FFmpegKit platform' : false);

  group('runFfmpegKitAsync cancellation races', () {
    test(
      'cancel while getReturnCode is suspended returns cancelled with no uncaught error',
      () async {
        final errors = <Object>[];
        await runZonedGuarded(() async {
          final token = _Token();
          final returnCodeGate = Completer<ReturnCode?>();
          final cancelledIds = <int>[];
          final future = runFfmpegKitAsyncWithHooksForTest(
            failLabel: 'kit-rc',
            cancellation: token,
            cancelSession: (id) async => cancelledIds.add(id),
            executeAsync: (onComplete) async {
              onComplete(() => returnCodeGate.future, () async => 'stderr');
              return 7;
            },
          );
          await Future<void>.delayed(Duration.zero);
          token.cancel();
          final result = await future;
          expect(result.outcome, FfmpegOutcome.cancelled);
          expect(cancelledIds, [7]);

          returnCodeGate.complete(ReturnCode(0));
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }, (error, _) => errors.add(error));

        expect(errors, isEmpty);
      },
    );

    test(
      'cancel while getOutput is suspended returns cancelled with no uncaught error',
      () async {
        final errors = <Object>[];
        await runZonedGuarded(() async {
          final token = _Token();
          final outputGate = Completer<String?>();
          final cancelledIds = <int>[];
          final future = runFfmpegKitAsyncWithHooksForTest(
            failLabel: 'kit-out',
            cancellation: token,
            cancelSession: (id) async => cancelledIds.add(id),
            executeAsync: (onComplete) async {
              onComplete(() async => ReturnCode(1), () => outputGate.future);
              return 9;
            },
          );
          await Future<void>.delayed(Duration.zero);
          token.cancel();
          final result = await future;
          expect(result.outcome, FfmpegOutcome.cancelled);
          expect(cancelledIds, [9]);

          outputGate.complete('late failure output');
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }, (error, _) => errors.add(error));

        expect(errors, isEmpty);
      },
    );

    test(
      'timeout during suspended executeAsync cancels late session id',
      () async {
        final launchGate = Completer<int?>();
        final cancelledIds = <int>[];
        final result = await runFfmpegKitAsyncWithHooksForTest(
          failLabel: 'kit-launch-timeout',
          timeout: const Duration(milliseconds: 30),
          cancelSession: (id) async => cancelledIds.add(id),
          executeAsync: (_) => launchGate.future,
        );
        expect(result.outcome, FfmpegOutcome.timedOut);
        expect(cancelledIds, isEmpty);

        launchGate.complete(42);
        await Future<void>.delayed(const Duration(milliseconds: 10));
        expect(cancelledIds, [42]);
      },
    );

    test(
      'cancel during suspended executeAsync cancels late session id',
      () async {
        final token = _Token();
        final launchGate = Completer<int?>();
        final cancelledIds = <int>[];
        final future = runFfmpegKitAsyncWithHooksForTest(
          failLabel: 'kit-launch-cancel',
          cancellation: token,
          cancelSession: (id) async => cancelledIds.add(id),
          executeAsync: (_) => launchGate.future,
        );
        await Future<void>.delayed(Duration.zero);
        token.cancel();
        final result = await future;
        expect(result.outcome, FfmpegOutcome.cancelled);

        launchGate.complete(43);
        await Future<void>.delayed(const Duration(milliseconds: 10));
        expect(cancelledIds, [43]);
      },
    );
  });
}

final class _Token implements FfmpegCancellation {
  bool _cancelled = false;
  final List<void Function()> _hooks = [];

  @override
  bool get isCancelled => _cancelled;

  void cancel() {
    if (_cancelled) return;
    _cancelled = true;
    for (final hook in List<void Function()>.of(_hooks)) {
      hook();
    }
  }

  @override
  void onCancel(void Function() hook) {
    if (_cancelled) {
      hook();
      return;
    }
    _hooks.add(hook);
  }
}

File _writeStub(Directory temp) {
  if (Platform.isWindows) {
    return File('${temp.path}/ffmpeg-stub.cmd')
      ..writeAsStringSync(_stubBatchScript);
  }
  final stub = File('${temp.path}/ffmpeg-stub')..writeAsStringSync(_stubScript);
  Process.runSync('chmod', <String>['+x', stub.path]);
  return stub;
}
