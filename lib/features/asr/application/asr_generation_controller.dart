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
import 'dart:io';

import 'package:logging/logging.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:uuid/uuid.dart';

import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/riverpod/async_value_x.dart';
import 'package:enjoy_player/data/db/media_registry_provider.dart';
import 'package:enjoy_player/features/ai/application/ai_services.dart';
import 'package:enjoy_player/features/ai/domain/byok_not_configured_failure.dart';
import 'package:enjoy_player/features/ai/domain/models/asr_long_form_phase.dart';
import 'package:enjoy_player/features/ai/domain/models/asr_request.dart';
import 'package:enjoy_player/features/ai/domain/models/asr_result.dart';
import 'package:enjoy_player/features/asr/application/asr_failure_messages.dart';
import 'package:enjoy_player/features/asr/application/asr_generation_job.dart';
import 'package:enjoy_player/features/asr/data/asr_audio_extractor.dart';
import 'package:enjoy_player/features/asr/data/asr_long_form_attempt_store.dart';
import 'package:enjoy_player/core/analytics/analytics_events.dart';
import 'package:enjoy_player/core/analytics/analytics_failure_reason.dart';
import 'package:enjoy_player/core/analytics/analytics_provider.dart';
import 'package:enjoy_player/core/application/single_flight_gate.dart';
import 'package:enjoy_player/features/asr/domain/asr_audio_extraction_failure.dart';
import 'package:enjoy_player/features/asr/domain/asr_long_form_constants.dart';
import 'package:enjoy_player/features/asr/domain/asr_long_form_job_exception.dart';
import 'package:enjoy_player/features/asr/domain/asr_long_form_models.dart';
import 'package:enjoy_player/features/asr/domain/asr_timeline_builder.dart';
import 'package:enjoy_player/features/transcript/application/transcript_repository_provider.dart';

part 'asr_generation_controller.g.dart';

final Logger _log = logNamed('asr.controller');
const _uuid = Uuid();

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

    ref
        .read(analyticsProvider)
        .capture(
          AnalyticsEvents.transcriptGenerationRequested,
          properties: AnalyticsEvents.transcriptRequested(
            source: AnalyticsEvents.sourceAsr,
            mediaKind: kind.name,
          ),
        );

    final fallbackLanguage = await _resolveLanguage(null, mediaId);
    if (fallbackLanguage == null) {
      _setError('asrErrorGeneric');
      return;
    }
    final effectiveLanguage = autoDetect
        ? null
        : (language?.trim().isNotEmpty == true
              ? language!.trim()
              : fallbackLanguage);
    final trackFallbackLanguage = effectiveLanguage ?? fallbackLanguage;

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
  }) async {
    final startedAt = DateTime.now();
    AsrExtractedAudio? extracted;
    final attemptStore = ref.read(asrLongFormAttemptStoreProvider);
    try {
      final mediaDurationMs = await _resolveMediaDurationMs(mediaSourceUri);
      final durationSeconds = mediaDurationMs > 0
          ? mediaDurationMs / 1000
          : null;
      final isLongForm =
          durationSeconds != null &&
          durationSeconds >= kLongFormMinDurationSeconds;

      AsrLongFormAttempt? attempt;
      if (isLongForm) {
        attempt = await attemptStore.load(mediaId);
        if (attempt == null) {
          attempt = AsrLongFormAttempt(
            mediaId: mediaId,
            idempotencyKey: _uuid.v4(),
            language: requestedLanguage,
            declaredDurationSeconds: durationSeconds,
            startedAt: DateTime.now(),
          );
          await attemptStore.save(attempt);
        }
      } else {
        await attemptStore.clear(mediaId);
      }

      final resumeJobId = attempt?.jobId;
      final skipExtract = resumeJobId != null && resumeJobId.isNotEmpty;

      if (!skipExtract) {
        if (mediaSourceUri == null || mediaSourceUri.isEmpty) {
          _setError('asrErrorUnsupportedSource');
          return;
        }
        _setPhase(AsrGenerationPhase.extracting);
        final extractor = ref.read(asrAudioExtractorProvider);
        try {
          extracted = await extractor.extractAudioFile(
            mediaSourceUri: mediaSourceUri,
            kind: kind,
            onProgress: (p) {
              if (cancel.isCompleted) return;
              _updateJob((j) => j.copyWith(progress: p));
            },
          );
        } on AsrAudioExtractionException catch (e) {
          _log.info('Audio extraction failed: ${e.reason.name}');
          _setError(asrExtractionMessageKey(e.reason));
          return;
        }

        if (extracted.byteLength <= 0) {
          _setError('asrErrorGeneric');
          return;
        }
      }

      if (cancel.isCompleted) {
        await attemptStore.clear(mediaId);
        _setCancelled();
        return;
      }

      if (!isLongForm) {
        _setPhase(AsrGenerationPhase.recognizing);
      }
      final asrService = ref.read(asrServiceProvider);
      final req = AsrRequest(
        audioPath: extracted?.filePath,
        filename: 'asr-${mediaId.hashCode}.wav',
        language: requestedLanguage,
        responseFormat: 'json',
        durationSeconds: durationSeconds,
        idempotencyKey: attempt?.idempotencyKey,
        existingJobId: resumeJobId,
        existingMediaReference: attempt?.mediaReference,
        shouldCancel: () => cancel.isCompleted,
        onLongFormPhase: (phase) {
          if (cancel.isCompleted) return;
          switch (phase) {
            case AsrLongFormClientPhase.uploading:
              _setPhase(AsrGenerationPhase.uploading);
            case AsrLongFormClientPhase.polling:
              _setPhase(AsrGenerationPhase.polling);
          }
        },
        onLongFormUploaded: (mediaReference) {
          final current = attempt;
          if (current == null) return;
          final next = current.copyWith(mediaReference: mediaReference);
          attempt = next;
          unawaited(attemptStore.save(next));
        },
        onLongFormJobAccepted: (jobId, mediaReference) {
          final current = attempt;
          if (current == null) return;
          final next = current.copyWith(
            jobId: jobId,
            mediaReference: mediaReference,
          );
          attempt = next;
          unawaited(attemptStore.save(next));
        },
      );

      final AsrResult result;
      try {
        result = await asrService.transcribe(req);
      } on ByokNotConfiguredFailure catch (_) {
        _setError('asrErrorByokMissing', reason: AnalyticsFailureReason.auth);
        return;
      } on AsrLongFormJobException catch (e) {
        if (e.category == 'cancelled' || cancel.isCompleted) {
          await attemptStore.clear(mediaId);
          _setCancelled();
          return;
        }
        _log.info('Long-form job failed: ${e.category}');
        await attemptStore.clear(mediaId);
        final key = asrLongFormFailureMessageKey(e);
        _setError(
          key,
          creditsFailure: key == 'asrErrorCreditsExhausted'
              ? const CreditsFailure('')
              : null,
          reason: asrLongFormFailureReason(e.category),
        );
        return;
      } on Object catch (e, st) {
        _log.warning('ASR call failed', e, st);
        if (cancel.isCompleted) {
          await attemptStore.clear(mediaId);
          _setCancelled();
          return;
        }
        _setError(
          asrProviderFailureMessageKey(e),
          creditsFailure: e is CreditsFailure ? e : null,
          reason: asrProviderFailureReason(e),
        );
        return;
      }

      if (cancel.isCompleted) {
        await attemptStore.clear(mediaId);
        _setCancelled();
        return;
      }

      final lines = buildAsrTranscriptLines(
        result: result,
        mediaDurationMs: mediaDurationMs,
      );
      if (lines.isEmpty) {
        await attemptStore.clear(mediaId);
        _setError('asrErrorNoSpeech');
        return;
      }

      if (cancel.isCompleted) {
        await attemptStore.clear(mediaId);
        _setCancelled();
        return;
      }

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
        _setError('asrErrorGeneric');
        return;
      }

      await _maybeUpdateMediaLanguage(
        detected: result.language,
        persistedLanguage: trackLanguage,
      );

      await attemptStore.clear(mediaId);

      if (cancel.isCompleted) {
        _setCancelled();
        return;
      }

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
      ref
          .read(analyticsProvider)
          .capture(
            AnalyticsEvents.transcriptGenerationCompleted,
            properties: AnalyticsEvents.transcriptCompleted(
              source: AnalyticsEvents.sourceAsr,
              durationSeconds: DateTime.now().difference(startedAt).inSeconds,
            ),
          );
    } finally {
      await extracted?.cleanup();
      extracted = null;
    }
  }

  Future<int> _resolveMediaDurationMs(String? mediaSourceUri) async {
    if (mediaSourceUri == null || mediaSourceUri.isEmpty) return 0;
    final media = await ref.read(mediaRegistryProvider).getById(mediaId);
    if (media != null && media.durationMs > 0) return media.durationMs;
    return 0;
  }

  Future<void> _maybeUpdateMediaLanguage({
    required String? detected,
    required String persistedLanguage,
  }) async {
    if (detected == null || detected.isEmpty) return;
    final registry = ref.read(mediaRegistryProvider);
    final hit = await registry.probeBoth(mediaId);
    final current = hit.video?.language ?? hit.audio?.language;
    if (current == null || current == persistedLanguage) return;
    await registry.updateLanguage(mediaId, detected);
  }

  /// Maps the worker's long-form failure categories onto the coarse
  /// analytics vocabulary (never raw categories in payloads).
  static AnalyticsFailureReason asrLongFormFailureReason(String category) =>
      switch (category) {
        'billing_exhausted' ||
        'credits_exhausted' => AnalyticsFailureReason.credits,
        'unsupported_media' => AnalyticsFailureReason.local,
        'provider_timeout' => AnalyticsFailureReason.network,
        'provider_failure' => AnalyticsFailureReason.server,
        _ => AnalyticsFailureReason.unknown,
      };

  /// Coarse analytics reason for a provider-side failure, kept in step with
  /// [asrProviderFailureMessageKey] so a server answer is never reported as a
  /// connection problem.
  ///
  /// Deliberately status-aware where `analyticsFailureReasonFromAppFailure`
  /// stays coarse (every non-5xx `NetworkFailure` reads as `network` there):
  /// ASR has to tell a rate limit from an outage from a rejected upload, and
  /// the two mappings must keep agreeing on the same status buckets.
  static AnalyticsFailureReason asrProviderFailureReason(Object error) {
    if (error is CreditsFailure || error is ProviderBillingFailure) {
      return AnalyticsFailureReason.credits;
    }
    if (error is AuthFailure) {
      if (error.byokProvider) return AnalyticsFailureReason.local;
      return switch (error.code) {
        AuthFailureCode.sessionRevoked ||
        AuthFailureCode.invalidCredentials => AnalyticsFailureReason.auth,
        AuthFailureCode.rateLimited ||
        AuthFailureCode.serverError => AnalyticsFailureReason.server,
        AuthFailureCode.unknown => AnalyticsFailureReason.unknown,
      };
    }
    if (error is NetworkFailure) {
      return switch (error.statusCode) {
        null => AnalyticsFailureReason.network,
        413 => AnalyticsFailureReason.local,
        429 || >= 500 => AnalyticsFailureReason.server,
        _ => AnalyticsFailureReason.unknown,
      };
    }
    if (error is TimeoutException ||
        error is SocketException ||
        error is HttpException ||
        error is HandshakeException) {
      return AnalyticsFailureReason.network;
    }
    return analyticsFailureReasonFromObject(error);
  }

  void _setPhase(AsrGenerationPhase phase) {
    if (_cancelToken?.isCompleted ?? false) return;
    _updateJob((j) => j.copyWith(phase: phase));
  }

  void _setError(
    String messageKey, {
    CreditsFailure? creditsFailure,
    AnalyticsFailureReason reason = AnalyticsFailureReason.unknown,
  }) {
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
    ref
        .read(analyticsProvider)
        .capture(
          AnalyticsEvents.transcriptGenerationFailed,
          properties: AnalyticsEvents.transcriptFailed(
            source: AnalyticsEvents.sourceAsr,
            reason: reason,
          ),
        );
  }

  void _setCancelled() {
    state = AsyncValue.data(
      AsrGenerationJob(
        mediaId: mediaId,
        language: '',
        phase: AsrGenerationPhase.cancelled,
        completedAt: DateTime.now(),
      ),
    );
    ref
        .read(analyticsProvider)
        .capture(
          AnalyticsEvents.transcriptGenerationFailed,
          properties: AnalyticsEvents.transcriptFailed(
            source: AnalyticsEvents.sourceAsr,
            reason: AnalyticsFailureReason.cancelled,
          ),
        );
  }

  void _updateJob(AsrGenerationJob Function(AsrGenerationJob) update) {
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncValue.data(update(current));
  }
}

/// Singleton extractor (cheap; no state).
@Riverpod(keepAlive: true)
AsrAudioExtractor asrAudioExtractor(Ref ref) => const AsrAudioExtractor();
