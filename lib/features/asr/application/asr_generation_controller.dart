/// End-to-end ASR transcript generation controller.
///
/// Orchestrates the pipeline:
///   1. Resolve media (target type) — refuse unknown mediaIds.
///   2. Extract audio (skip for audio-only sources / long-form resume).
///   3. Call [AsrService.transcribe] (Enjoy short-clip or long-form job).
///   4. Build a [TranscriptLine] timeline via [buildAsrTranscriptLines].
///   5. Upsert a deterministic `source: 'ai'` row via
///      [TranscriptRepository.upsertAsrGeneratedTrack].
///   6. Update the media row's language when the ASR result reports a
///      different language (FR-012).
///
/// Cancellation: a per-`mediaId` [Completer] acts as the cancel token.
/// Starting a new pass cancels the prior in-flight [Future] cleanly
/// (FR-015). UI binds to `state` (a `AsyncValue<AsrGenerationJob?>`).
library;

import 'dart:async';

import 'package:logging/logging.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:enjoy_player/core/analytics/analytics_events.dart';
import 'package:enjoy_player/core/analytics/analytics_provider.dart';
import 'package:enjoy_player/core/application/single_flight_gate.dart';
import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/data/db/media_registry_provider.dart';
import 'package:enjoy_player/features/asr/application/asr_failure_analytics.dart';
import 'package:enjoy_player/features/asr/application/asr_generation_job.dart';
import 'package:enjoy_player/features/asr/application/asr_generation_pipeline.dart';
import 'package:enjoy_player/features/asr/application/asr_task_tracker.dart';
import 'package:enjoy_player/features/library/domain/media.dart';

part 'asr_generation_controller.g.dart';

final Logger _log = logNamed('asr.controller');

@riverpod
class AsrGenerationController extends _$AsrGenerationController {
  Completer<void>? _cancelToken;
  final SingleFlightGate _gate = SingleFlightGate();

  @override
  AsyncValue<AsrGenerationJob?> build(String mediaId) {
    ref.onDispose(() {
      final c = _cancelToken;
      if (c != null && !c.isCompleted) c.complete();
      _cancelToken = null;
    });
    return const AsyncValue.data(null);
  }

  /// Whether a generation is currently in flight for [mediaId].
  bool get isInFlight => _gate.inFlight;

  /// Starts (or supersedes) a generation pass. Returns a [Future] that
  /// completes when the pass is done (success, error, or cancellation).
  Future<void> generateTranscript({
    String? language,
    bool autoDetect = false,
    String? mediaSourceUri,
    MediaKind kind = MediaKind.video,
  }) async {
    final prior = _cancelToken;
    if (prior != null && !prior.isCompleted) {
      prior.complete();
    }
    final cancel = Completer<void>();
    _cancelToken = cancel;
    final keepAlive = ref.keepAlive();

    final task = AsrTaskTracker(
      analytics: ref.read(analyticsProvider),
      taskId: AnalyticsEvents.newTaskId(),
      mediaKind: kind.name,
    );
    task.requested();

    try {
      await _gate.run(
        (() async {
          final String? fallbackLanguage;
          try {
            fallbackLanguage = await _resolveLanguage(null, mediaId);
          } on Object catch (e, st) {
            _log.warning('ASR language lookup failed', e, st);
            _setError(
              'asrErrorGeneric',
              task: task,
              reason: asrProviderFailureReason(e),
              cancel: cancel,
            );
            return;
          }
          if (cancel.isCompleted) {
            _setCancelled(task: task, cancel: cancel);
            return;
          }
          if (fallbackLanguage == null) {
            _setError('asrErrorGeneric', task: task, cancel: cancel);
            return;
          }
          final effectiveLanguage = autoDetect
              ? null
              : (language?.trim().isNotEmpty == true
                    ? language!.trim()
                    : fallbackLanguage);
          final trackFallbackLanguage = effectiveLanguage ?? fallbackLanguage;

          if (!_isCurrentRun(cancel)) {
            task.failed(AnalyticsFailureReason.cancelled);
            return;
          }

          state = AsyncValue.data(
            AsrGenerationJob(
              mediaId: mediaId,
              language: trackFallbackLanguage,
              phase: AsrGenerationPhase.idle,
              startedAt: DateTime.now(),
            ),
          );

          final pipeline = AsrGenerationPipeline(
            ref: ref,
            mediaId: mediaId,
            onPhase: (phase) => _setPhase(phase, cancel: cancel),
            onProgress: (p) =>
                _updateJob((j) => j.copyWith(progress: p), cancel: cancel),
            onError:
                (
                  messageKey, {
                  required task,
                  creditsFailure,
                  required reason,
                }) => _setError(
                  messageKey,
                  task: task,
                  creditsFailure: creditsFailure,
                  reason: reason,
                  cancel: cancel,
                ),
            onCancelled: ({required task}) =>
                _setCancelled(task: task, cancel: cancel),
            onSuccess:
                ({
                  required language,
                  required detectedLanguage,
                  required startedAt,
                  required trackId,
                  required task,
                }) => _setSuccess(
                  language: language,
                  detectedLanguage: detectedLanguage,
                  startedAt: startedAt,
                  trackId: trackId,
                  task: task,
                  cancel: cancel,
                ),
          );

          await pipeline.run(
            cancel: cancel,
            requestedLanguage: effectiveLanguage,
            fallbackLanguage: trackFallbackLanguage,
            mediaSourceUri: mediaSourceUri,
            kind: kind,
            task: task,
          );
        })(),
      );
    } finally {
      keepAlive.close();
    }
  }

  /// Cancels the in-flight job (if any) for [mediaId]. The job's future
  /// completes with `AsrGenerationPhase.cancelled`; no row is written.
  Future<void> cancel() async {
    final c = _cancelToken;
    if (c != null && !c.isCompleted) c.complete();
  }

  /// Clears the latest terminal state so the UI can re-trigger without
  /// holding the previous `errorMessage`.
  void clear() {
    state = const AsyncValue.data(null);
  }

  Future<String?> _resolveLanguage(String? override, String mediaId) async {
    if (override != null && override.isNotEmpty) return override;
    final media = await ref.read(mediaRegistryProvider).getById(mediaId);
    if (media == null) return null;
    if (media.language.isNotEmpty) return media.language;
    return 'en';
  }

  bool _isCurrentRun(Completer<void> cancel) =>
      ref.mounted && identical(_cancelToken, cancel);

  void _setPhase(AsrGenerationPhase phase, {required Completer<void> cancel}) {
    if (!_isCurrentRun(cancel) || cancel.isCompleted) return;
    _updateJob((j) => j.copyWith(phase: phase), cancel: cancel);
  }

  void _setError(
    String messageKey, {
    required AsrTaskTracker task,
    CreditsFailure? creditsFailure,
    AnalyticsFailureReason reason = AnalyticsFailureReason.unknown,
    required Completer<void> cancel,
  }) {
    if (_isCurrentRun(cancel)) {
      state = AsyncValue.data(
        AsrGenerationJob(
          mediaId: mediaId,
          language: '',
          phase: AsrGenerationPhase.error,
          errorMessage: messageKey,
          creditsFailure: creditsFailure,
          completedAt: DateTime.now(),
        ),
      );
    }
    task.failed(reason);
  }

  void _setCancelled({
    required AsrTaskTracker task,
    required Completer<void> cancel,
  }) {
    if (_isCurrentRun(cancel)) {
      state = AsyncValue.data(
        AsrGenerationJob(
          mediaId: mediaId,
          language: '',
          phase: AsrGenerationPhase.cancelled,
          completedAt: DateTime.now(),
        ),
      );
    }
    task.failed(AnalyticsFailureReason.cancelled);
  }

  void _setSuccess({
    required String language,
    required String? detectedLanguage,
    required DateTime startedAt,
    required String trackId,
    required AsrTaskTracker task,
    required Completer<void> cancel,
  }) {
    final firstCueReadyMs = task.stopwatch.elapsedMilliseconds;
    if (_isCurrentRun(cancel)) {
      state = AsyncValue.data(
        AsrGenerationJob(
          mediaId: mediaId,
          language: language,
          phase: AsrGenerationPhase.success,
          detectedLanguage: detectedLanguage,
          progress: 1.0,
          startedAt: startedAt,
          completedAt: DateTime.now(),
          trackId: trackId,
        ),
      );
    }
    task.completed(firstCueReadyMs: firstCueReadyMs);
  }

  void _updateJob(
    AsrGenerationJob Function(AsrGenerationJob) update, {
    required Completer<void> cancel,
  }) {
    if (!_isCurrentRun(cancel)) return;
    final current = state.value;
    if (current == null) return;
    state = AsyncValue.data(update(current));
  }
}
