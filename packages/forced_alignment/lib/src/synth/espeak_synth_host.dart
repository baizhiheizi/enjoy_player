import 'dart:async';
import 'dart:isolate';

import 'package:forced_alignment/src/failures.dart';
import 'package:forced_alignment/src/request.dart';
import 'package:forced_alignment/src/synth/espeak_ng_synthesizer.dart';
import 'package:forced_alignment/src/synth/native_paths.dart';
import 'package:forced_alignment/src/synth/spoken_reference.dart';
import 'package:logging/logging.dart';
import 'package:meta/meta.dart';

final _log = Logger('forced_alignment');

final class _EspeakBatchJob {
  const _EspeakBatchJob({
    required this.id,
    required this.reply,
    required this.texts,
    required this.language,
    this.libraryPath,
    this.dataPath,
    this.phonemesOnly = false,
    this.progressPort,
  });

  final int id;
  final SendPort reply;
  final List<String> texts;
  final String language;
  final String? libraryPath;
  final String? dataPath;
  final bool phonemesOnly;
  final SendPort? progressPort;
}

final class _EspeakCancel {
  const _EspeakCancel(this.id);

  final int id;
}

final class _EspeakBatchResult {
  const _EspeakBatchResult(this.results, this.synthesizedCount);

  final List<Object> results;
  final int synthesizedCount;
}

/// One long-lived isolate owns every eSpeak-NG call.
///
/// eSpeak-NG process-global APIs are not safe across overlapping
/// `Isolate.spawn` workers. All production synth goes through this host;
/// DTW isolates receive a finished [ReferenceAudio] only.
@pragma('vm:entry-point')
void _espeakSynthIsolateMain(SendPort ready) {
  final inbox = ReceivePort();
  var cancelled = false;
  int? currentId;

  Future<void> runBatchJob(_EspeakBatchJob message) async {
    currentId = message.id;
    cancelled = false;
    setEspeakNativePathOverrides(
      libraryPath: message.libraryPath,
      dataPath: message.dataPath,
    );
    final results = <Object>[];
    var synthesizedCount = 0;
    final synthesizer = EspeakNgSynthesizer(
      isCancelled: () => cancelled,
      phonemesOnly: message.phonemesOnly,
    );
    try {
      for (var i = 0; i < message.texts.length; i++) {
        if (i > 0) await Future<void>.delayed(Duration.zero);
        if (cancelled) {
          results.add(
            const SpokenReferenceException(
              reason: AlignmentFailureReason.cancelled,
              message: 'spoken reference cancelled',
            ),
          );
          break;
        }
        try {
          results.add(
            synthesizer.synthesize(
              text: message.texts[i],
              language: message.language,
            ),
          );
          synthesizedCount++;
          message.progressPort?.send(synthesizedCount);
        } on SpokenReferenceException catch (e) {
          results.add(e);
          if (e.reason == AlignmentFailureReason.cancelled ||
              e.reason == AlignmentFailureReason.unsupportedLanguage) {
            break;
          }
        } catch (e, st) {
          _log.warning('eSpeak synth isolate failed', e, st);
          results.add(SpokenReferenceException(message: e.toString()));
        }
      }
      message.reply.send(_EspeakBatchResult(results, synthesizedCount));
    } finally {
      currentId = null;
      cancelled = false;
    }
  }

  inbox.listen((message) {
    if (message is _EspeakCancel) {
      if (currentId == message.id) cancelled = true;
      return;
    }
    if (message is! _EspeakBatchJob) return;
    unawaited(runBatchJob(message));
  });
  ready.send(inbox.sendPort);
}

/// Serial production synthesizer. Safe to call from many `align` jobs.
final class EspeakSynthHost {
  /// Default idle watchdog budget per synthesized item.
  static const Duration kDefaultItemTimeout = Duration(seconds: 30);

  static Isolate? _isolate;
  static SendPort? _commands;
  static ReceivePort? _errorPort;
  static ReceivePort? _exitPort;
  // Long-lived host subscriptions are cancelled in _resetHostState().
  // ignore: cancel_subscriptions
  static StreamSubscription<Object?>? _errorSub;
  // Long-lived host subscriptions are cancelled in _resetHostState().
  // ignore: cancel_subscriptions
  static StreamSubscription<Object?>? _exitSub;
  static Completer<SendPort>? _readyCompleter;
  static Completer<Object>? _activeDone;
  static int? _activeId;
  static Future<void>? _starting;
  static Future<void> _queue = Future<void>.value();
  static int _nextId = 1;
  static int _debugReceivePortCount = 0;
  static int _debugLastBatchSynthesizedCount = 0;

  @visibleForTesting
  static int get debugReceivePortCount => _debugReceivePortCount;

  @visibleForTesting
  static int get debugLastBatchSynthesizedCount =>
      _debugLastBatchSynthesizedCount;

  @visibleForTesting
  static void Function(int synthesizedCount)? debugOnBatchItemSynthesized;

  @visibleForTesting
  static void Function(SendPort ready)? debugIsolateEntryOverride;

  @visibleForTesting
  static Duration? debugItemTimeoutOverride;

  @visibleForTesting
  static void debugResetReceivePortCount() {
    _debugReceivePortCount = 0;
  }

  @visibleForTesting
  static void debugResetBatchHooks() {
    _debugLastBatchSynthesizedCount = 0;
    debugOnBatchItemSynthesized = null;
    debugIsolateEntryOverride = null;
    debugItemTimeoutOverride = null;
  }

  @visibleForTesting
  static void debugKillHost() => _killHost();

  static void _failWaiters(SpokenReferenceException error) {
    final ready = _readyCompleter;
    _readyCompleter = null;
    if (ready != null && !ready.isCompleted) {
      ready.completeError(error);
    }
    final active = _activeDone;
    _activeDone = null;
    _activeId = null;
    if (active != null && !active.isCompleted) {
      active.completeError(error);
    }
  }

  static void _resetHostState() {
    final errorSub = _errorSub;
    final exitSub = _exitSub;
    final errorPort = _errorPort;
    final exitPort = _exitPort;
    _errorSub = null;
    _exitSub = null;
    _errorPort = null;
    _exitPort = null;
    _isolate = null;
    _commands = null;
    _starting = null;
    if (errorSub != null) unawaited(errorSub.cancel());
    if (exitSub != null) unawaited(exitSub.cancel());
    errorPort?.close();
    exitPort?.close();
  }

  static void _killHost() {
    final isolate = _isolate;
    _resetHostState();
    isolate?.kill(priority: Isolate.immediate);
  }

  static void _handleHostCrash(String detail) {
    _log.warning(detail);
    _resetHostState();
    _failWaiters(SpokenReferenceException(message: detail));
  }

  static Future<void> _ensureStarted() async {
    if (_commands != null) return;
    _starting ??= () async {
      final ready = ReceivePort();
      final readyCompleter = Completer<SendPort>();
      final errorPort = ReceivePort();
      final exitPort = ReceivePort();
      _readyCompleter = readyCompleter;
      _errorPort = errorPort;
      _exitPort = exitPort;
      // Listen for uncaught errors and unexpected exit so a native crash/OOM
      // fails waiters immediately and lets the next job respawn a clean host.
      _errorSub = errorPort.listen((message) {
        if (!identical(_errorPort, errorPort)) return;
        _handleHostCrash('eSpeak synth isolate crashed: $message');
      });
      _exitSub = exitPort.listen((_) {
        if (!identical(_exitPort, exitPort)) return;
        _handleHostCrash('eSpeak synth isolate exited unexpectedly');
      });
      final readySub = ready.listen((message) {
        if (!readyCompleter.isCompleted) {
          readyCompleter.complete(message as SendPort);
        }
      });
      try {
        final entry = debugIsolateEntryOverride ?? _espeakSynthIsolateMain;
        final isolate = await Isolate.spawn(
          entry,
          ready.sendPort,
          onError: errorPort.sendPort,
          onExit: exitPort.sendPort,
          debugName: 'espeak_synth',
        );
        _isolate = isolate;
        _commands = await readyCompleter.future;
      } finally {
        _readyCompleter = null;
        await readySub.cancel();
        ready.close();
      }
    }();
    try {
      await _starting;
    } catch (_) {
      _resetHostState();
      rethrow;
    }
  }

  /// Speak [text] on the dedicated eSpeak isolate (one job at a time).
  ///
  /// [phonemesOnly] skips copying PCM onto the Dart heap (YouTube IPA).
  static Future<ReferenceAudio> synthesize({
    required String text,
    required String language,
    AlignmentCancelToken? cancel,
    bool phonemesOnly = false,
    Duration? itemTimeout,
  }) async {
    final results = await synthesizeBatch(
      texts: [text],
      language: language,
      cancel: cancel,
      phonemesOnly: phonemesOnly,
      itemTimeout: itemTimeout,
    );
    final raw = results.single;
    if (raw is SpokenReferenceException) throw raw;
    if (raw is ReferenceAudio) return raw;
    throw SpokenReferenceException(
      message: 'unexpected synth payload ${raw.runtimeType}',
    );
  }

  /// Speak [texts] sequentially on the dedicated eSpeak isolate in one round-trip.
  ///
  /// Each entry in the returned list is a [ReferenceAudio] or a
  /// [SpokenReferenceException]. Supports cooperative cancellation between items.
  static Future<List<Object>> synthesizeBatch({
    required List<String> texts,
    required String language,
    AlignmentCancelToken? cancel,
    bool phonemesOnly = false,
    Duration? itemTimeout,
  }) {
    if (cancel?.isCancelled ?? false) {
      return Future<List<Object>>.error(
        const SpokenReferenceException(
          reason: AlignmentFailureReason.cancelled,
          message: 'spoken reference cancelled',
        ),
      );
    }
    if (texts.isEmpty) {
      return Future<List<Object>>.value(const <Object>[]);
    }
    final previous = _queue;
    final released = Completer<void>();
    _queue = released.future;
    return () async {
      await previous;
      try {
        return await _synthesizeBatchUnlocked(
          texts: texts,
          language: language,
          cancel: cancel,
          phonemesOnly: phonemesOnly,
          itemTimeout: itemTimeout,
        );
      } finally {
        released.complete();
      }
    }();
  }

  static Future<List<Object>> _synthesizeBatchUnlocked({
    required List<String> texts,
    required String language,
    AlignmentCancelToken? cancel,
    bool phonemesOnly = false,
    Duration? itemTimeout,
  }) async {
    await _ensureStarted();
    if (cancel?.isCancelled ?? false) {
      throw const SpokenReferenceException(
        reason: AlignmentFailureReason.cancelled,
        message: 'spoken reference cancelled',
      );
    }
    final id = _nextId++;
    _debugReceivePortCount++;
    final reply = ReceivePort();
    final progress = ReceivePort();
    final done = Completer<Object>();
    _activeDone = done;
    _activeId = id;

    final watchdogDuration =
        itemTimeout ?? debugItemTimeoutOverride ?? kDefaultItemTimeout;
    Timer? watchdog;
    void armWatchdog() {
      watchdog?.cancel();
      watchdog = Timer(watchdogDuration, () {
        if (done.isCompleted) return;
        _killHost();
        done.completeError(
          const SpokenReferenceException(
            reason: AlignmentFailureReason.timedOut,
            message: 'eSpeak synth timed out',
          ),
        );
      });
    }

    final replySub = reply.listen((message) {
      if (!done.isCompleted) done.complete(message as Object);
    });
    final onItem = debugOnBatchItemSynthesized;
    final progressSub = progress.listen((count) {
      if (count is int) {
        armWatchdog();
        onItem?.call(count);
      }
    });

    armWatchdog();
    _commands!.send(
      _EspeakBatchJob(
        id: id,
        reply: reply.sendPort,
        texts: texts,
        language: language,
        libraryPath: await resolveEspeakLibraryPathAsync(),
        dataPath: await resolveEspeakDataPathAsync(),
        phonemesOnly: phonemesOnly,
        progressPort: progress.sendPort,
      ),
    );
    cancel?.onCancel(() {
      if (done.isCompleted || _activeId != id) return;
      _commands?.send(_EspeakCancel(id));
    });
    try {
      final raw = await done.future;
      if (raw is _EspeakBatchResult) {
        _debugLastBatchSynthesizedCount = raw.synthesizedCount;
        if (cancel?.isCancelled ?? false) {
          throw const SpokenReferenceException(
            reason: AlignmentFailureReason.cancelled,
            message: 'spoken reference cancelled',
          );
        }
        return raw.results;
      }
      if (cancel?.isCancelled ?? false) {
        throw const SpokenReferenceException(
          reason: AlignmentFailureReason.cancelled,
          message: 'spoken reference cancelled',
        );
      }
      if (raw is List<Object>) return raw;
      throw SpokenReferenceException(
        message: 'unexpected synth payload ${raw.runtimeType}',
      );
    } finally {
      watchdog?.cancel();
      if (identical(_activeDone, done)) {
        _activeDone = null;
        _activeId = null;
      }
      await replySub.cancel();
      await progressSub.cancel();
      progress.close();
      reply.close();
    }
  }
}
