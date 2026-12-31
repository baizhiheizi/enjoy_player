import 'dart:async';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:forced_alignment/src/alignment_pipeline.dart';
import 'package:forced_alignment/src/cue_window.dart';
import 'package:forced_alignment/src/failures.dart';
import 'package:forced_alignment/src/request.dart';
import 'package:forced_alignment/src/synth/spoken_reference.dart';
import 'package:forced_alignment/src/types.dart';
import 'package:logging/logging.dart';
import 'package:meta/meta.dart';

final _log = Logger('forced_alignment');

final class IsolateTimeout implements Exception {
  const IsolateTimeout();
}

final class IsolateCancelled implements Exception {
  const IsolateCancelled();
}

final class IsolateCrashed implements Exception {
  const IsolateCrashed(this.message);

  final String message;

  @override
  String toString() => 'IsolateCrashed($message)';
}

final class AlignIsolateJob {
  const AlignIsolateJob({
    required this.sourcePcm,
    required this.transcript,
    required this.language,
    this.timeOffset = 0,
    this.reference,
  });

  final Float32List sourcePcm;
  final String transcript;
  final String language;
  final double timeOffset;

  /// Prebuilt spoken reference. Production synth runs on [EspeakSynthHost]
  /// before this job; DTW isolates must not call eSpeak-NG.
  final ReferenceAudio? reference;
}

final class AlignCueSpec {
  const AlignCueSpec({
    required this.id,
    required this.startTime,
    required this.endTime,
    required this.startSample,
    required this.endSample,
    required this.transcript,
    required this.reference,
  });

  final Object? id;
  final double startTime;
  final double endTime;
  final int startSample;
  final int endSample;
  final String transcript;
  final ReferenceAudio? reference;
}

final class AlignSegmentsIsolateJob {
  const AlignSegmentsIsolateJob({
    required this.sourcePcm,
    required this.language,
    required this.cues,
  });

  final Float32List sourcePcm;
  final String language;
  final List<AlignCueSpec> cues;
}

final class AlignSegmentsIsolateResult {
  const AlignSegmentsIsolateResult({
    required this.timeline,
    this.lastCueFailure,
    this.criticalFailure,
  });

  final List<TimelineEntry> timeline;
  final AlignmentFailureReason? lastCueFailure;
  final AlignmentFailure? criticalFailure;
}

bool _isCriticalCueFailure(AlignmentFailureReason reason) =>
    reason == AlignmentFailureReason.cancelled ||
    reason == AlignmentFailureReason.timedOut ||
    reason == AlignmentFailureReason.unsupportedLanguage ||
    reason == AlignmentFailureReason.audioUnavailable ||
    reason == AlignmentFailureReason.spokenReferenceUnavailable;

final class _AlignWorkerCancel {
  const _AlignWorkerCancel(this.id);

  final int id;
}

final class _AlignWholeMeta {
  const _AlignWholeMeta({
    required this.transcript,
    required this.language,
    required this.timeOffset,
    required this.reference,
  });

  final String transcript;
  final String language;
  final double timeOffset;
  final ReferenceAudio? reference;
}

final class _AlignSegmentsMeta {
  const _AlignSegmentsMeta({required this.language, required this.cues});

  final String language;
  final List<AlignCueSpec> cues;
}

final class _AlignWorkerRequest {
  const _AlignWorkerRequest({
    required this.id,
    required this.reply,
    this.progressPort,
    this.transferredPcm,
    this.wholeMeta,
    this.segmentsMeta,
  });

  final int id;
  final SendPort reply;
  final SendPort? progressPort;
  // TransferableTypedData moves PCM ownership across the SendPort without
  // duplicating multi-MB Float32 buffers on every job.
  final TransferableTypedData? transferredPcm;
  final _AlignWholeMeta? wholeMeta;
  final _AlignSegmentsMeta? segmentsMeta;
}

Float32List _materializePcm(TransferableTypedData? transferred) {
  if (transferred == null) return Float32List(0);
  return transferred.materialize().asFloat32List();
}

@pragma('vm:entry-point')
void _alignWorkerMain(SendPort ready) {
  final inbox = ReceivePort();
  var cancelled = false;
  int? currentId;

  void handleWhole(
    int id,
    SendPort reply,
    Float32List sourcePcm,
    _AlignWholeMeta job,
  ) {
    currentId = id;
    cancelled = false;
    try {
      final result = runAlignPipeline(
        sourcePcm: sourcePcm,
        transcript: job.transcript,
        language: job.language,
        timeOffset: job.timeOffset,
        reference: job.reference,
      );
      reply.send(result);
    } catch (e, st) {
      _log.warning('alignment isolate failed', e, st);
      reply.send(
        AlignmentFailure(
          reason: AlignmentFailureReason.internal,
          message: e.toString(),
        ),
      );
    } finally {
      currentId = null;
      cancelled = false;
    }
  }

  void handleSegments(
    int id,
    SendPort reply,
    SendPort? progressPort,
    Float32List sourcePcm,
    _AlignSegmentsMeta job,
  ) {
    currentId = id;
    cancelled = false;
    try {
      final successes = <TimelineEntry>[];
      AlignmentFailureReason? lastCueFailure;
      var completed = 0;
      for (final cue in job.cues) {
        if (cancelled) {
          reply.send(
            const AlignSegmentsIsolateResult(
              timeline: [],
              criticalFailure: AlignmentFailure(
                reason: AlignmentFailureReason.cancelled,
              ),
            ),
          );
          return;
        }
        final slice = Float32List.sublistView(
          sourcePcm,
          cue.startSample,
          cue.endSample,
        );
        final outcome = runAlignPipeline(
          sourcePcm: slice,
          transcript: cue.transcript,
          language: job.language,
          timeOffset: cue.startTime,
          reference: cue.reference,
        );
        if (outcome is AlignmentResult) {
          for (final entry in outcome.timeline) {
            successes.add(
              withSegmentId(
                clampTimelineToCueWindow(
                  entry,
                  startTime: cue.startTime,
                  endTime: cue.endTime,
                ),
                cue.id,
              ),
            );
          }
        } else if (outcome is AlignmentFailure) {
          if (_isCriticalCueFailure(outcome.reason)) {
            reply.send(
              AlignSegmentsIsolateResult(
                timeline: const [],
                criticalFailure: outcome,
              ),
            );
            return;
          }
          lastCueFailure = outcome.reason;
        }
        completed++;
        progressPort?.send(completed);
      }
      reply.send(
        AlignSegmentsIsolateResult(
          timeline: successes,
          lastCueFailure: lastCueFailure,
        ),
      );
    } catch (e, st) {
      _log.warning('alignment segments isolate failed', e, st);
      reply.send(
        AlignSegmentsIsolateResult(
          timeline: const [],
          criticalFailure: AlignmentFailure(
            reason: AlignmentFailureReason.internal,
            message: e.toString(),
          ),
        ),
      );
    } finally {
      currentId = null;
      cancelled = false;
    }
  }

  inbox.listen((message) {
    if (message is _AlignWorkerCancel) {
      if (currentId == message.id) cancelled = true;
      return;
    }
    if (message is! _AlignWorkerRequest) return;
    final sourcePcm = _materializePcm(message.transferredPcm);
    if (message.wholeMeta != null) {
      handleWhole(message.id, message.reply, sourcePcm, message.wholeMeta!);
    } else if (message.segmentsMeta != null) {
      handleSegments(
        message.id,
        message.reply,
        message.progressPort,
        sourcePcm,
        message.segmentsMeta!,
      );
    }
  });
  ready.send(inbox.sendPort);
}

final class _AlignWorkerHost {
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
  static int _debugSpawnCount = 0;
  static void Function(SendPort ready)? _debugEntryOverride;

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

  static void _handleWorkerCrash(String message) {
    _log.warning(message);
    _resetHostState();
    final err = IsolateCrashed(message);
    final ready = _readyCompleter;
    _readyCompleter = null;
    if (ready != null && !ready.isCompleted) {
      ready.completeError(err);
    }
    final active = _activeDone;
    _activeDone = null;
    _activeId = null;
    if (active != null && !active.isCompleted) {
      active.completeError(err);
    }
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
      _errorSub = errorPort.listen((message) {
        if (!identical(_errorPort, errorPort)) return;
        _handleWorkerCrash('alignment isolate crashed: $message');
      });
      _exitSub = exitPort.listen((_) {
        if (!identical(_exitPort, exitPort)) return;
        _handleWorkerCrash('alignment isolate exited unexpectedly');
      });
      final readySub = ready.listen((message) {
        if (!readyCompleter.isCompleted) {
          readyCompleter.complete(message as SendPort);
        }
      });
      try {
        _debugSpawnCount++;
        final isolate = await Isolate.spawn(
          _debugEntryOverride ?? _alignWorkerMain,
          ready.sendPort,
          onError: errorPort.sendPort,
          onExit: exitPort.sendPort,
          debugName: 'forced_alignment_worker',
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
    } catch (e, st) {
      _resetHostState();
      _log.warning('failed to spawn alignment isolate', e, st);
      rethrow;
    }
  }

  static void _killWorker() {
    final isolate = _isolate;
    _resetHostState();
    isolate?.kill(priority: Isolate.immediate);
  }

  static Future<Object> run({
    AlignIsolateJob? wholeJob,
    AlignSegmentsIsolateJob? segmentsJob,
    AlignmentCancelToken? cancel,
    required Duration timeout,
    Duration? perItemTimeout,
  }) {
    if (cancel?.isCancelled ?? false) {
      return Future<Object>.error(const IsolateCancelled());
    }
    final previous = _queue;
    final released = Completer<void>();
    _queue = released.future;
    return () async {
      await previous;
      try {
        if (cancel?.isCancelled ?? false) {
          throw const IsolateCancelled();
        }
        await _ensureStarted();
        if (cancel?.isCancelled ?? false) {
          throw const IsolateCancelled();
        }
        final id = _nextId++;
        final receive = ReceivePort();
        final progress = perItemTimeout == null ? null : ReceivePort();
        final done = Completer<Object>();
        _activeDone = done;
        _activeId = id;

        Timer? totalTimer;
        Timer? itemWatchdog;

        void triggerTimeout() {
          if (done.isCompleted) return;
          _commands?.send(_AlignWorkerCancel(id));
          _killWorker();
          if (cancel?.isCancelled ?? false) {
            done.completeError(const IsolateCancelled());
          } else {
            done.completeError(const IsolateTimeout());
          }
        }

        void armItemWatchdog() {
          final budget = perItemTimeout;
          if (budget == null) return;
          itemWatchdog?.cancel();
          itemWatchdog = Timer(budget, triggerTimeout);
        }

        totalTimer = Timer(timeout, triggerTimeout);
        armItemWatchdog();

        final sub = receive.listen((message) {
          if (!done.isCompleted) done.complete(message as Object);
        });
        final progressSub = progress?.listen((_) {
          armItemWatchdog();
        });

        final sourcePcm = wholeJob?.sourcePcm ?? segmentsJob!.sourcePcm;
        final transferredPcm = sourcePcm.isEmpty
            ? null
            : TransferableTypedData.fromList([sourcePcm]);

        _commands!.send(
          _AlignWorkerRequest(
            id: id,
            reply: receive.sendPort,
            progressPort: progress?.sendPort,
            transferredPcm: transferredPcm,
            wholeMeta: wholeJob == null
                ? null
                : _AlignWholeMeta(
                    transcript: wholeJob.transcript,
                    language: wholeJob.language,
                    timeOffset: wholeJob.timeOffset,
                    reference: wholeJob.reference,
                  ),
            segmentsMeta: segmentsJob == null
                ? null
                : _AlignSegmentsMeta(
                    language: segmentsJob.language,
                    cues: segmentsJob.cues,
                  ),
          ),
        );
        cancel?.onCancel(() {
          if (done.isCompleted || _activeId != id) return;
          _commands?.send(_AlignWorkerCancel(id));
          _killWorker();
          if (!done.isCompleted) {
            done.completeError(const IsolateCancelled());
          }
        });
        try {
          return await done.future;
        } finally {
          totalTimer.cancel();
          itemWatchdog?.cancel();
          if (identical(_activeDone, done)) {
            _activeDone = null;
            _activeId = null;
          }
          await sub.cancel();
          await progressSub?.cancel();
          progress?.close();
          receive.close();
        }
      } finally {
        released.complete();
      }
    }();
  }
}

@visibleForTesting
int get debugAlignWorkerSpawnCount => _AlignWorkerHost._debugSpawnCount;

@visibleForTesting
void debugResetAlignWorkerStats() {
  _AlignWorkerHost._debugSpawnCount = 0;
  _AlignWorkerHost._debugEntryOverride = null;
}

@visibleForTesting
void debugSetAlignWorkerEntryOverride(void Function(SendPort ready)? entry) {
  _AlignWorkerHost._killWorker();
  _AlignWorkerHost._debugEntryOverride = entry;
}

@visibleForTesting
void debugKillAlignWorkerForTest() => _AlignWorkerHost._killWorker();

/// Runs [runAlignPipeline] off the calling isolate. Kills the worker on
/// cancel or timeout. Does not initialize eSpeak-NG.
Future<Object> runAlignJobInIsolate({
  required AlignIsolateJob job,
  AlignmentCancelToken? cancel,
  required Duration timeout,
}) => _AlignWorkerHost.run(wholeJob: job, cancel: cancel, timeout: timeout);

/// Runs all cue DTW alignments for a multi-cue transcript inside one worker
/// isolate so `sourcePcm` crosses the isolate boundary only once (zero-copy).
Future<Object> runAlignSegmentsJobInIsolate({
  required AlignSegmentsIsolateJob job,
  AlignmentCancelToken? cancel,
  required Duration timeout,
  Duration? perItemTimeout,
}) => _AlignWorkerHost.run(
  segmentsJob: job,
  cancel: cancel,
  timeout: timeout,
  perItemTimeout: perItemTimeout,
);
