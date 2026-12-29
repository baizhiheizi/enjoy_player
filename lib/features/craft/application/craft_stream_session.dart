/// The Craft 2.0 SSE stream session: event reducers over the streaming
/// accumulator plus the subscription runner.
///
/// Riverpod-free: the owning controller supplies the callbacks that publish
/// steps and failures into `CraftEntriesState`, and persists the done entry
/// itself. `cancelOnError: true` and the mounted-gating of every state write
/// stay controller policy (the callbacks gate).
library;

import 'dart:async';

import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/data/api/services/ai/craft_ai_api.dart';
import 'package:enjoy_player/features/craft/application/craft_failure_mapper.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/domain/craft_failure.dart';
import 'package:logging/logging.dart';
import 'package:uuid/uuid.dart';

/// Streaming-card status published while the voice is being transcribed.
const String kCraftStreamStatusTranscribing = 'transcribing';

/// Streaming-card status published while the rewrite is being produced or
/// awaited (also the initial status of a text submission).
const String kCraftStreamStatusRewriting = 'rewriting';

/// Streaming-card status published once the rewrite finished and audio is
/// being synthesized.
const String kCraftStreamStatusSynthesizing = 'synthesizing';

/// Builds the provisional streaming entry shown before the first SSE event.
CraftEntryModel pendingCraftStreamEntry({
  required CraftInputKind inputKind,
  required String sourceText,
  required String targetLanguage,
  String? id,
}) => CraftEntryModel(
  id: id ?? 'pending-${const Uuid().v4()}',
  inputKind: inputKind,
  inputMode: CraftInputMode.nativeOrMixed,
  sourceText: sourceText,
  targetLanguage: targetLanguage,
  naturalText: '',
  conciseText: '',
  formalText: '',
  createdAt: DateTime.now().toUtc(),
  updatedAt: DateTime.now().toUtc(),
  isStreaming: true,
);

/// One accumulator advance: the next streaming entry plus the streaming
/// status to publish (`null` keeps the current status).
typedef CraftStreamStep = ({CraftEntryModel entry, String? status});

/// Applies one accumulate-able SSE event to the streaming accumulator.
/// Terminal events (`done` / `error`) are session-level, not reducer-level,
/// so they return the accumulator unchanged.
CraftStreamStep reduceCraftStreamStep(
  CraftEntryModel current,
  CraftStreamEvent event,
) => switch (event) {
  CraftEntryCreatedEvent(:final id, :final createdAt) => (
    entry: CraftEntryModel(
      id: id,
      inputKind: current.inputKind,
      inputMode: current.inputMode,
      sourceText: current.sourceText,
      targetLanguage: current.targetLanguage,
      naturalText: '',
      conciseText: '',
      formalText: '',
      createdAt: createdAt,
      updatedAt: createdAt,
      isStreaming: true,
    ),
    status: null,
  ),
  CraftSourceEvent(
    :final sourceText,
    :final detectedLanguage,
    :final inputMode,
  ) =>
    (
      entry: current.copyWith(
        sourceText: sourceText,
        sourceLanguage: detectedLanguage,
        inputMode: inputMode,
      ),
      status: kCraftStreamStatusRewriting,
    ),
  CraftRewriteDoneEvent(
    :final inputMode,
    :final naturalText,
    :final conciseText,
    :final formalText,
    :final highlights,
    :final tip,
  ) =>
    (
      entry: current.copyWith(
        inputMode: inputMode,
        naturalText: naturalText,
        conciseText: conciseText,
        formalText: formalText,
        highlights: highlights,
        tip: tip,
      ),
      status: kCraftStreamStatusSynthesizing,
    ),
  CraftAudioReadyEvent(
    :final variant,
    :final voice,
    :final speed,
    :final audioUrl,
    :final durationMs,
  ) =>
    (
      entry: current.copyWith(
        voice: voice,
        audioVariants: {
          ...current.audioVariants,
          CraftEntryModel.audioVariantKey(
            variant: variant,
            voice: voice,
            speed: speed,
          ): CraftAudioVariantMeta(
            audioUrl: audioUrl,
            durationMs: durationMs,
          ),
        },
      ),
      status: null,
    ),
  _ => (entry: current, status: null),
};

/// How one stream run ended.
sealed class CraftStreamOutcome {
  const CraftStreamOutcome();
}

/// The server confirmed the entry with a `done` event; [entry] is the
/// persisted candidate (`isStreaming: false`).
final class CraftStreamDone extends CraftStreamOutcome {
  const CraftStreamDone(this.entry);

  final CraftEntryModel entry;
}

/// The server handed a long voice transcript off to Draft Review.
final class CraftStreamLongTextHandoff extends CraftStreamOutcome {
  const CraftStreamLongTextHandoff(this.event);

  final CraftLongTextHandoffEvent event;
}

/// The stream ended without a `done` event (error event, transport error,
/// or cancellation).
final class CraftStreamIncomplete extends CraftStreamOutcome {
  const CraftStreamIncomplete();
}

typedef CraftStreamStepCallback = void Function(CraftStreamStep step);
typedef CraftStreamFailureCallback = void Function(CraftFailure failure);

/// Runs one Craft SSE stream to completion, reducing accumulate-able events
/// through [reduceCraftStreamStep] and delegating every publication to the
/// injected callbacks.
final class CraftStreamSession {
  CraftStreamSession({
    required this.inputKind,
    required this.initialEntry,
    required this.streamFactory,
    required this.onStep,
    required this.onFailure,
    Logger? log,
  }) : _log = log ?? logNamed('craft.stream');

  final CraftInputKind inputKind;
  final CraftEntryModel initialEntry;
  final Stream<CraftStreamEvent> Function() streamFactory;
  final CraftStreamStepCallback onStep;
  final CraftStreamFailureCallback onFailure;
  final Logger _log;

  StreamSubscription<CraftStreamEvent>? _sub;
  Completer<void>? _completer;

  /// Subscribes and waits for the stream to finish. A synchronous setup
  /// error from [streamFactory] propagates to the caller.
  Future<CraftStreamOutcome> run() {
    final completer = Completer<void>();
    _completer = completer;
    CraftEntryModel current = initialEntry;
    CraftEntryModel? persisted;
    CraftLongTextHandoffEvent? handoff;
    _sub = streamFactory().listen(
      (event) {
        switch (event) {
          case CraftLongTextHandoffEvent():
            handoff = event;
            unawaited(_sub?.cancel());
            _sub = null;
            _finish(completer);
          case CraftDoneEvent(:final entry):
            persisted = entry.copyWith(isStreaming: false);
          case CraftErrorEvent(:final error, :final message, :final statusCode):
            final failure = craftFailureFromSseError(
              message,
              statusCode,
              error: error,
            );
            _log.warning(
              'Craft SSE error event: status=${statusCode ?? -1} '
              'category=${failure.runtimeType}',
            );
            onFailure(failure);
          case _:
            final step = reduceCraftStreamStep(current, event);
            current = step.entry;
            onStep(step);
        }
      },
      onError: (Object error, StackTrace st) {
        _log.warning('Craft SSE stream failed: $error', error, st);
        onFailure(
          mapCraftFailure(error, isVoice: inputKind == CraftInputKind.voice),
        );
        _finish(completer);
      },
      onDone: () => _finish(completer),
      cancelOnError: true,
    );
    return completer.future.then((_) {
      final handoffEvent = handoff;
      if (handoffEvent != null) return CraftStreamLongTextHandoff(handoffEvent);
      final done = persisted;
      return done != null
          ? CraftStreamDone(done)
          : const CraftStreamIncomplete();
    });
  }

  /// Stops the subscription and releases a waiting [run]; the run completes
  /// as [CraftStreamIncomplete].
  Future<void> cancel() async {
    await _sub?.cancel();
    _sub = null;
    final completer = _completer;
    if (completer != null && !completer.isCompleted) completer.complete();
    _completer = null;
  }

  void _finish(Completer<void> completer) {
    if (!completer.isCompleted) completer.complete();
  }
}
