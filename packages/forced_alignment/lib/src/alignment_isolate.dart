import 'dart:async';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:logging/logging.dart';
import 'package:meta/meta.dart';

import 'alignment_pipeline.dart';
import 'cue_window.dart';
import 'failures.dart';
import 'request.dart';
import 'synth/spoken_reference.dart';
import 'types.dart';

final _log = Logger('forced_alignment');

final class IsolateTimeout implements Exception {
  const IsolateTimeout();
}

final class IsolateCancelled implements Exception {
  const IsolateCancelled();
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

final class _AlignWorkerRequest {
  const _AlignWorkerRequest({
    required this.id,
    required this.reply,
    this.wholeJob,
    this.segmentsJob,
  });

  final int id;
  final SendPort reply;
  final AlignIsolateJob? wholeJob;
  final AlignSegmentsIsolateJob? segmentsJob;
}

@pragma('vm:entry-point')
void _alignWorkerMain(SendPort ready) {
  final inbox = ReceivePort();
  var cancelled = false;
  int? currentId;

  void handleWhole(int id, SendPort reply, AlignIsolateJob job) {
    currentId = id;
    cancelled = false;
    try {
      final result = runAlignPipeline(
        sourcePcm: job.sourcePcm,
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

  void handleSegments(int id, SendPort reply, AlignSegmentsIsolateJob job) {
    currentId = id;
    cancelled = false;
    try {
      final successes = <TimelineEntry>[];
      AlignmentFailureReason? lastCueFailure;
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
          job.sourcePcm,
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
    if (message.wholeJob != null) {
      handleWhole(message.id, message.reply, message.wholeJob!);
    } else if (message.segmentsJob != null) {
      handleSegments(message.id, message.reply, message.segmentsJob!);
    }
  });
  ready.send(inbox.sendPort);
}

final class _AlignWorkerHost {
  static Isolate? _isolate;
  static SendPort? _commands;
  static Future<void>? _starting;
  static Future<void> _queue = Future<void>.value();
  static int _nextId = 1;
  static int _debugSpawnCount = 0;

  static Future<void> _ensureStarted() async {
    if (_commands != null) return;
    _starting ??= () async {
      final ready = ReceivePort();
      try {
        _debugSpawnCount++;
        final isolate = await Isolate.spawn(
          _alignWorkerMain,
          ready.sendPort,
          debugName: 'forced_alignment_worker',
        );
        _isolate = isolate;
        _commands = await ready.first as SendPort;
      } finally {
        ready.close();
      }
    }();
    try {
      await _starting;
    } catch (e, st) {
      _starting = null;
      _isolate = null;
      _commands = null;
      _log.warning('failed to spawn alignment isolate', e, st);
      rethrow;
    }
  }

  static void _killWorker() {
    final isolate = _isolate;
    _isolate = null;
    _commands = null;
    _starting = null;
    isolate?.kill(priority: Isolate.immediate);
  }

  static Future<Object> run({
    AlignIsolateJob? wholeJob,
    AlignSegmentsIsolateJob? segmentsJob,
    AlignmentCancelToken? cancel,
    required Duration timeout,
  }) {
    if (cancel?.isCancelled ?? false) {
      return Future<Object>.error(const IsolateCancelled());
    }
    final previous = _queue;
    final released = Completer<void>();
    _queue = released.future;
    return () async {
      try {
        await previous;
      } catch (_) {}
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
        final done = Completer<Object>();
        final sub = receive.listen((message) {
          if (!done.isCompleted) done.complete(message as Object);
        });
        _commands!.send(
          _AlignWorkerRequest(
            id: id,
            reply: receive.sendPort,
            wholeJob: wholeJob,
            segmentsJob: segmentsJob,
          ),
        );
        cancel?.onCancel(() {
          if (done.isCompleted) return;
          _commands?.send(_AlignWorkerCancel(id));
          _killWorker();
          if (!done.isCompleted) {
            done.completeError(const IsolateCancelled());
          }
        });
        try {
          return await done.future.timeout(timeout);
        } on TimeoutException {
          _commands?.send(_AlignWorkerCancel(id));
          _killWorker();
          if (cancel?.isCancelled ?? false) {
            throw const IsolateCancelled();
          }
          throw const IsolateTimeout();
        } finally {
          await sub.cancel();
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
}

/// Runs [runAlignPipeline] off the calling isolate. Kills the worker on
/// cancel or timeout. Does not initialize eSpeak-NG.
Future<Object> runAlignJobInIsolate({
  required AlignIsolateJob job,
  AlignmentCancelToken? cancel,
  required Duration timeout,
}) => _AlignWorkerHost.run(wholeJob: job, cancel: cancel, timeout: timeout);

/// Runs all cue DTW alignments for a multi-cue transcript inside one worker
/// isolate so `sourcePcm` crosses the isolate boundary only once.
Future<Object> runAlignSegmentsJobInIsolate({
  required AlignSegmentsIsolateJob job,
  AlignmentCancelToken? cancel,
  required Duration timeout,
}) => _AlignWorkerHost.run(segmentsJob: job, cancel: cancel, timeout: timeout);
