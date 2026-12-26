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

import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/riverpod/async_value_x.dart';
import 'package:enjoy_player/data/db/media_registry_provider.dart';
import 'package:enjoy_player/features/ai/application/ai_services.dart';
import 'package:enjoy_player/features/ai/domain/byok_not_configured_failure.dart';
import 'package:enjoy_player/features/ai/domain/models/asr_result.dart';
import 'package:enjoy_player/features/asr/application/asr_failure_analytics.dart';
import 'package:enjoy_player/features/asr/application/asr_failure_messages.dart';
import 'package:enjoy_player/features/asr/application/asr_generation_job.dart';
import 'package:enjoy_player/features/asr/application/asr_long_form_coordinator.dart';
import 'package:enjoy_player/features/asr/data/asr_audio_extractor.dart';
import 'package:enjoy_player/features/asr/data/asr_long_form_attempt_store.dart';
import 'package:enjoy_player/core/analytics/analytics.dart';
import 'package:enjoy_player/core/analytics/analytics_events.dart';
import 'package:enjoy_player/core/analytics/analytics_provider.dart';
import 'package:enjoy_player/core/application/single_flight_gate.dart';
import 'package:enjoy_player/features/asr/domain/asr_audio_extraction_failure.dart';
import 'package:enjoy_player/features/ai/domain/models/asr_long_form_constants.dart';
import 'package:enjoy_player/features/ai/domain/models/asr_long_form_job_exception.dart';
import 'package:enjoy_player/features/ai/domain/models/asr_long_form_models.dart';
import 'package:enjoy_player/features/asr/domain/asr_timeline_builder.dart';
import 'package:enjoy_player/features/library/application/library_repository_provider.dart';
import 'package:enjoy_player/features/transcript/application/transcript_repository_provider.dart';

part 'asr_generation_controller.g.dart';

final Logger _log = logNamed('asr.controller');

typedef _TranscribeInputs = ({
  Completer<void> cancel,
  String? audioPath,
  AsrLongFormAttempt? attempt,
  double? durationSeconds,
  bool isLongForm,
  String? requestedLanguage,
  _AsrTaskTracker task,
});

final class _AsrTaskTracker {
  _AsrTaskTracker({
    required this.analytics,
    required this.taskId,
    required this.mediaKind,
  }) : stopwatch = Stopwatch()..start();

  final Analytics analytics;
  final String taskId;
  final String mediaKind;
  final Stopwatch stopwatch;
  bool _terminalEmitted = false;

  void requested() {
    analytics.capture(
      AnalyticsEvents.transcriptGenerationRequested,
      properties: AnalyticsEvents.transcriptRequested(
        source: AnalyticsEvents.sourceAsr,
        mediaKind: mediaKind,
        taskId: taskId,
      ),
    );
  }

  void completed({required int? firstCueReadyMs}) {
    if (_terminalEmitted) return;
    _terminalEmitted = true;
    stopwatch.stop();
    analytics.capture(
      AnalyticsEvents.transcriptGenerationCompleted,
      properties: AnalyticsEvents.transcriptCompleted(
        source: AnalyticsEvents.sourceAsr,
        durationSeconds: stopwatch.elapsed.inSeconds,
        taskId: taskId,
        durationMs: stopwatch.elapsedMilliseconds,
        firstCueReadyMs: firstCueReadyMs,
      ),
    );
  }

  void failed(AnalyticsFailureReason reason) {
    if (_terminalEmitted) return;
    _terminalEmitted = true;
    stopwatch.stop();
    analytics.capture(
      AnalyticsEvents.transcriptGenerationFailed,
      properties: AnalyticsEvents.transcriptFailed(
        source: AnalyticsEvents.sourceAsr,
        reason: reason,
        taskId: taskId,
        durationMs: stopwatch.elapsedMilliseconds,
      ),
    );
  }
}

@Riverpod(keepAlive: true)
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

    final task = _AsrTaskTracker(
      analytics: ref.read(analyticsProvider),
      taskId: AnalyticsEvents.newTaskId(),
      mediaKind: kind.name,
    );
    task.requested();

    final String? fallbackLanguage;
    try {
      fallbackLanguage = await _resolveLanguage(null, mediaId);
    } on Object catch (e, st) {
      _log.warning('ASR language lookup failed', e, st);
      _setError(
        'asrErrorGeneric',
        task: task,
        reason: asrProviderFailureReason(e),
      );
      return;
    }
    if (cancel.isCompleted) {
      _setCancelled(task: task);
      return;
    }
    if (fallbackLanguage == null) {
      _setError('asrErrorGeneric', task: task);
      return;
    }
    final effectiveLanguage = autoDetect
        ? null
        : (language?.trim().isNotEmpty == true
              ? language!.trim()
              : fallbackLanguage);
    final trackFallbackLanguage = effectiveLanguage ?? fallbackLanguage;

    if (!ref.mounted) {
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

    await _gate.run(
      _run(
        cancel: cancel,
        requestedLanguage: effectiveLanguage,
        fallbackLanguage: trackFallbackLanguage,
        mediaSourceUri: mediaSourceUri,
        kind: kind,
        task: task,
      ),
    );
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

  Future<void> _run({
    required Completer<void> cancel,
    required String? requestedLanguage,
    required String fallbackLanguage,
    required String? mediaSourceUri,
    required MediaKind kind,
    required _AsrTaskTracker task,
  }) async {
    final startedAt = DateTime.now();
    AsrExtractedAudio? extracted;
    try {
      final mediaDurationMs = await _resolveMediaDurationMs(mediaSourceUri);
      final durationSeconds = mediaDurationMs > 0
          ? mediaDurationMs / 1000
          : null;
      final isLongForm =
          durationSeconds != null &&
          durationSeconds >= kLongFormMinDurationSeconds;
      final longForm = _longFormCoordinator();
      final attempt = await longForm.prepareAttempt(
        mediaId: mediaId,
        isLongForm: isLongForm,
        durationSeconds: durationSeconds,
        requestedLanguage: requestedLanguage,
      );
      final resumeJobId = attempt?.jobId;
      if (resumeJobId == null || resumeJobId.isEmpty) {
        extracted = await _extractAudio(
          cancel: cancel,
          mediaSourceUri: mediaSourceUri,
          kind: kind,
          task: task,
        );
        if (extracted == null) return;
      }

      if (await _abortIfCancelled(cancel.isCompleted, task: task)) return;
      final result = await _transcribe((
        cancel: cancel,
        audioPath: extracted?.filePath,
        attempt: attempt,
        durationSeconds: durationSeconds,
        isLongForm: isLongForm,
        requestedLanguage: requestedLanguage,
        task: task,
      ));
      if (result == null) return;

      await _persistResult(
        cancel: cancel,
        result: result,
        mediaDurationMs: mediaDurationMs,
        fallbackLanguage: fallbackLanguage,
        startedAt: startedAt,
        task: task,
      );
    } on Object catch (e, st) {
      _log.warning('Unexpected ASR generation failure', e, st);
      if (cancel.isCompleted) {
        _setCancelled(task: task);
      } else {
        _setError(
          asrProviderFailureMessageKey(e),
          creditsFailure: e is CreditsFailure ? e : null,
          reason: asrProviderFailureReason(e),
          task: task,
        );
      }
    } finally {
      task.failed(
        cancel.isCompleted
            ? AnalyticsFailureReason.cancelled
            : AnalyticsFailureReason.unknown,
      );
      await extracted?.cleanup();
      extracted = null;
    }
  }

  AsrLongFormCoordinator _longFormCoordinator() =>
      AsrLongFormCoordinator(ref.read(asrLongFormAttemptStoreProvider));

  Future<AsrExtractedAudio?> _extractAudio({
    required Completer<void> cancel,
    required String? mediaSourceUri,
    required MediaKind kind,
    required _AsrTaskTracker task,
  }) async {
    if (mediaSourceUri == null || mediaSourceUri.isEmpty) {
      _setError(
        'asrErrorUnsupportedSource',
        reason: AnalyticsFailureReason.local,
        task: task,
      );
      return null;
    }
    _setPhase(AsrGenerationPhase.extracting);
    final extractor = ref.read(asrAudioExtractorProvider);
    try {
      final extracted = await extractor.extractAudioFile(
        mediaSourceUri: mediaSourceUri,
        kind: kind,
        onProgress: (p) {
          if (cancel.isCompleted) return;
          _updateJob((j) => j.copyWith(progress: p));
        },
      );
      if (extracted.byteLength <= 0) {
        _setError(
          'asrErrorGeneric',
          reason: AnalyticsFailureReason.local,
          task: task,
        );
        return null;
      }
      return extracted;
    } on AsrAudioExtractionException catch (e) {
      _log.info('Audio extraction failed: ${e.reason.name}');
      _setError(
        asrExtractionMessageKey(e.reason),
        reason: AnalyticsFailureReason.local,
        task: task,
      );
      return null;
    }
  }

  Future<AsrResult?> _transcribe(_TranscribeInputs inputs) async {
    if (!inputs.isLongForm) _setPhase(AsrGenerationPhase.recognizing);
    final asrService = ref.read(asrServiceProvider);
    final longForm = _longFormCoordinator();
    final req = longForm.buildRequest(
      mediaId: mediaId,
      audioPath: inputs.audioPath,
      attempt: inputs.attempt,
      durationSeconds: inputs.durationSeconds,
      requestedLanguage: inputs.requestedLanguage,
      isCancelled: () => inputs.cancel.isCompleted,
      onPhase: _setPhase,
    );

    final AsrResult result;
    try {
      result = await asrService.transcribe(req);
    } on ByokNotConfiguredFailure catch (_) {
      _setError(
        'asrErrorByokMissing',
        reason: AnalyticsFailureReason.auth,
        task: inputs.task,
      );
      return null;
    } on AsrLongFormJobException catch (e) {
      final aborted = e.category == 'cancelled' || inputs.cancel.isCompleted;
      if (await _abortIfCancelled(aborted, task: inputs.task)) return null;
      _log.info('Long-form job failed: ${e.category}');
      await longForm.clearAttempt(mediaId);
      final key = asrLongFormFailureMessageKey(e);
      _setError(
        key,
        creditsFailure: key == 'asrErrorCreditsExhausted'
            ? const CreditsFailure('')
            : null,
        reason: asrLongFormFailureReason(e.category),
        task: inputs.task,
      );
      return null;
    } on Object catch (e, st) {
      _log.warning('ASR call failed', e, st);
      if (await _abortIfCancelled(
        inputs.cancel.isCompleted,
        task: inputs.task,
      )) {
        return null;
      }
      _setError(
        asrProviderFailureMessageKey(e),
        creditsFailure: e is CreditsFailure ? e : null,
        reason: asrProviderFailureReason(e),
        task: inputs.task,
      );
      return null;
    }
    return result;
  }

  Future<void> _persistResult({
    required Completer<void> cancel,
    required AsrResult result,
    required int mediaDurationMs,
    required String fallbackLanguage,
    required DateTime startedAt,
    required _AsrTaskTracker task,
  }) async {
    if (await _abortIfCancelled(cancel.isCompleted, task: task)) return;

    final lines = buildAsrTranscriptLines(
      result: result,
      mediaDurationMs: mediaDurationMs,
    );
    if (lines.isEmpty) {
      await ref.read(asrLongFormAttemptStoreProvider).clear(mediaId);
      _setError(
        'asrErrorNoSpeech',
        reason: AnalyticsFailureReason.local,
        task: task,
      );
      return;
    }

    if (await _abortIfCancelled(cancel.isCompleted, task: task)) return;

    _setPhase(AsrGenerationPhase.persisting);
    final repo = ref.read(transcriptRepositoryProvider);
    final trackLanguage = result.language?.trim().isNotEmpty == true
        ? result.language!.trim()
        : fallbackLanguage;
    final trackId = await repo.upsertAsrGeneratedTrack(
      mediaId: mediaId,
      language: trackLanguage,
      lines: lines,
    );
    if (trackId == null) {
      _setError(
        'asrErrorGeneric',
        reason: AnalyticsFailureReason.local,
        task: task,
      );
      return;
    }

    await _maybeUpdateMediaLanguage(detected: result.language);

    await ref.read(asrLongFormAttemptStoreProvider).clear(mediaId);

    if (cancel.isCompleted) {
      _setCancelled(task: task);
      return;
    }

    final firstCueReadyMs = task.stopwatch.elapsedMilliseconds;
    if (ref.mounted) {
      state = AsyncValue.data(
        AsrGenerationJob(
          mediaId: mediaId,
          language: trackLanguage,
          phase: AsrGenerationPhase.success,
          detectedLanguage: result.language,
          progress: 1.0,
          startedAt: startedAt,
          completedAt: DateTime.now(),
          trackId: trackId,
        ),
      );
    }
    task.completed(firstCueReadyMs: firstCueReadyMs);
  }

  Future<int> _resolveMediaDurationMs(String? mediaSourceUri) async {
    if (mediaSourceUri == null || mediaSourceUri.isEmpty) return 0;
    final media = await ref.read(mediaRegistryProvider).getById(mediaId);
    if (media != null && media.durationMs > 0) return media.durationMs;
    return 0;
  }

  Future<void> _maybeUpdateMediaLanguage({required String? detected}) async {
    if (detected == null || detected.trim().isEmpty) return;
    try {
      await ref
          .read(mediaLibraryRepositoryProvider)
          .updateMediaLanguage(mediaId, detected);
    } on FileFailure catch (e, st) {
      _log.warning('ASR language update skipped for $mediaId', e, st);
    }
  }

  /// Clears the persisted attempt and marks the pass cancelled; returns
  /// whether [cancelled] aborted the pass.
  Future<bool> _abortIfCancelled(
    bool cancelled, {
    required _AsrTaskTracker task,
  }) async {
    if (!cancelled) return false;
    await ref.read(asrLongFormAttemptStoreProvider).clear(mediaId);
    _setCancelled(task: task);
    return true;
  }

  void _setPhase(AsrGenerationPhase phase) {
    if (!ref.mounted) return;
    if (_cancelToken?.isCompleted ?? false) return;
    _updateJob((j) => j.copyWith(phase: phase));
  }

  void _setError(
    String messageKey, {
    required _AsrTaskTracker task,
    CreditsFailure? creditsFailure,
    AnalyticsFailureReason reason = AnalyticsFailureReason.unknown,
  }) {
    if (ref.mounted) {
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

  void _setCancelled({required _AsrTaskTracker task}) {
    if (ref.mounted) {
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

  void _updateJob(AsrGenerationJob Function(AsrGenerationJob) update) {
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncValue.data(update(current));
  }
}
