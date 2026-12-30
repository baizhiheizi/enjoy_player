/// Extraction, transcription, and persistence stage runner for ASR generation.
library;

import 'dart:async';

import 'package:logging/logging.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:enjoy_player/core/analytics/analytics_events.dart';
import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/data/db/media_registry_provider.dart';
import 'package:enjoy_player/features/ai/application/ai_services.dart';
import 'package:enjoy_player/features/ai/domain/byok_not_configured_failure.dart';
import 'package:enjoy_player/features/ai/domain/models/asr_long_form_constants.dart';
import 'package:enjoy_player/features/ai/domain/models/asr_long_form_job_exception.dart';
import 'package:enjoy_player/features/ai/domain/models/asr_long_form_models.dart';
import 'package:enjoy_player/features/ai/domain/models/asr_result.dart';
import 'package:enjoy_player/features/asr/application/asr_failure_analytics.dart';
import 'package:enjoy_player/features/asr/application/asr_failure_messages.dart';
import 'package:enjoy_player/features/asr/application/asr_generation_job.dart';
import 'package:enjoy_player/features/asr/application/asr_long_form_coordinator.dart';
import 'package:enjoy_player/features/asr/application/asr_task_tracker.dart';
import 'package:enjoy_player/features/asr/data/asr_audio_extractor.dart';
import 'package:enjoy_player/features/asr/data/asr_long_form_attempt_store.dart';
import 'package:enjoy_player/features/asr/domain/asr_audio_extraction_failure.dart';
import 'package:enjoy_player/features/asr/domain/asr_timeline_builder.dart';
import 'package:enjoy_player/features/library/application/library_repository_provider.dart';
import 'package:enjoy_player/features/transcript/application/transcript_repository_provider.dart';

final Logger _log = logNamed('asr.controller');

typedef _TranscribeInputs = ({
  Completer<void> cancel,
  String? audioPath,
  AsrLongFormAttempt? attempt,
  double? durationSeconds,
  bool isLongForm,
  String? requestedLanguage,
  AsrTaskTracker task,
});

/// Runs the extract -> transcribe -> persist pipeline for one media item.
final class AsrGenerationPipeline {
  const AsrGenerationPipeline({
    required this.ref,
    required this.mediaId,
    required this.onPhase,
    required this.onProgress,
    required this.onError,
    required this.onCancelled,
    required this.onSuccess,
  });

  final Ref ref;
  final String mediaId;
  final void Function(AsrGenerationPhase phase) onPhase;
  final void Function(double progress) onProgress;
  final void Function(
    String messageKey, {
    required AsrTaskTracker task,
    CreditsFailure? creditsFailure,
    required AnalyticsFailureReason reason,
  })
  onError;
  final void Function({required AsrTaskTracker task}) onCancelled;
  final void Function({
    required String language,
    required String? detectedLanguage,
    required DateTime startedAt,
    required String trackId,
    required AsrTaskTracker task,
  })
  onSuccess;

  Future<void> run({
    required Completer<void> cancel,
    required String? requestedLanguage,
    required String fallbackLanguage,
    required String? mediaSourceUri,
    required MediaKind kind,
    required AsrTaskTracker task,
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
        onCancelled(task: task);
      } else {
        onError(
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
    required AsrTaskTracker task,
  }) async {
    if (mediaSourceUri == null || mediaSourceUri.isEmpty) {
      onError(
        'asrErrorUnsupportedSource',
        reason: AnalyticsFailureReason.local,
        task: task,
      );
      return null;
    }
    onPhase(AsrGenerationPhase.extracting);
    final extractor = ref.read(asrAudioExtractorProvider);
    try {
      final extracted = await extractor.extractAudioFile(
        mediaSourceUri: mediaSourceUri,
        kind: kind,
        onProgress: (p) {
          if (cancel.isCompleted) return;
          onProgress(p);
        },
      );
      if (extracted.byteLength <= 0) {
        await extracted.cleanup();
        onError(
          'asrErrorGeneric',
          reason: AnalyticsFailureReason.local,
          task: task,
        );
        return null;
      }
      return extracted;
    } on AsrAudioExtractionException catch (e) {
      _log.info('Audio extraction failed: ${e.reason.name}');
      onError(
        asrExtractionMessageKey(e.reason),
        reason: AnalyticsFailureReason.local,
        task: task,
      );
      return null;
    }
  }

  Future<AsrResult?> _transcribe(_TranscribeInputs inputs) async {
    if (!inputs.isLongForm) onPhase(AsrGenerationPhase.recognizing);
    final asrService = ref.read(asrServiceProvider);
    final longForm = _longFormCoordinator();
    final req = longForm.buildRequest(
      mediaId: mediaId,
      audioPath: inputs.audioPath,
      attempt: inputs.attempt,
      durationSeconds: inputs.durationSeconds,
      requestedLanguage: inputs.requestedLanguage,
      isCancelled: () => inputs.cancel.isCompleted,
      onPhase: onPhase,
    );

    final AsrResult result;
    try {
      result = await asrService.transcribe(req);
    } on ByokNotConfiguredFailure catch (_) {
      onError(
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
      onError(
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
      onError(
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
    required AsrTaskTracker task,
  }) async {
    if (await _abortIfCancelled(cancel.isCompleted, task: task)) return;

    final lines = buildAsrTranscriptLines(
      result: result,
      mediaDurationMs: mediaDurationMs,
    );
    if (lines.isEmpty) {
      await ref.read(asrLongFormAttemptStoreProvider).clear(mediaId);
      onError(
        'asrErrorNoSpeech',
        reason: AnalyticsFailureReason.local,
        task: task,
      );
      return;
    }

    if (await _abortIfCancelled(cancel.isCompleted, task: task)) return;

    onPhase(AsrGenerationPhase.persisting);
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
      onError(
        'asrErrorGeneric',
        reason: AnalyticsFailureReason.local,
        task: task,
      );
      return;
    }

    await _maybeUpdateMediaLanguage(detected: result.language);

    await ref.read(asrLongFormAttemptStoreProvider).clear(mediaId);

    if (cancel.isCompleted) {
      onCancelled(task: task);
      return;
    }

    onSuccess(
      language: trackLanguage,
      detectedLanguage: result.language,
      startedAt: startedAt,
      trackId: trackId,
      task: task,
    );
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
    required AsrTaskTracker task,
  }) async {
    if (!cancelled) return false;
    await ref.read(asrLongFormAttemptStoreProvider).clear(mediaId);
    onCancelled(task: task);
    return true;
  }
}
