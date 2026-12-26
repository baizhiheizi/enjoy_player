/// Long-form ASR attempt preparation, persistence, and request assembly.
library;

import 'dart:async';

import 'package:uuid/uuid.dart';

import 'package:enjoy_player/features/ai/domain/models/asr_long_form_phase.dart';
import 'package:enjoy_player/features/ai/domain/models/asr_request.dart';
import 'package:enjoy_player/features/asr/application/asr_generation_job.dart';
import 'package:enjoy_player/features/asr/data/asr_long_form_attempt_store.dart';
import 'package:enjoy_player/features/ai/domain/models/asr_long_form_models.dart';

const _uuid = Uuid();

class AsrLongFormCoordinator {
  const AsrLongFormCoordinator(this.attemptStore);

  final AsrLongFormAttemptStore attemptStore;

  Future<AsrLongFormAttempt?> prepareAttempt({
    required String mediaId,
    required bool isLongForm,
    required double? durationSeconds,
    required String? requestedLanguage,
  }) async {
    if (!isLongForm || durationSeconds == null) {
      await attemptStore.clear(mediaId);
      return null;
    }
    final attempt = await attemptStore.load(mediaId);
    if (attempt != null) return attempt;
    final created = AsrLongFormAttempt(
      mediaId: mediaId,
      idempotencyKey: _uuid.v4(),
      language: requestedLanguage,
      declaredDurationSeconds: durationSeconds,
      startedAt: DateTime.now(),
    );
    await attemptStore.save(created);
    return created;
  }

  Future<void> clearAttempt(String mediaId) => attemptStore.clear(mediaId);

  AsrRequest buildRequest({
    required String mediaId,
    required String? audioPath,
    required AsrLongFormAttempt? attempt,
    required double? durationSeconds,
    required String? requestedLanguage,
    required bool Function() isCancelled,
    required void Function(AsrGenerationPhase phase) onPhase,
  }) {
    var currentAttempt = attempt;
    void updateAttempt(AsrLongFormAttempt Function(AsrLongFormAttempt) update) {
      final current = currentAttempt;
      if (current == null) return;
      final next = update(current);
      currentAttempt = next;
      unawaited(attemptStore.save(next));
    }

    return AsrRequest(
      audioPath: audioPath,
      filename: 'asr-${mediaId.hashCode}.wav',
      language: requestedLanguage,
      responseFormat: 'json',
      durationSeconds: durationSeconds,
      idempotencyKey: currentAttempt?.idempotencyKey,
      existingJobId: currentAttempt?.jobId,
      existingMediaReference: currentAttempt?.mediaReference,
      shouldCancel: isCancelled,
      onLongFormPhase: (phase) {
        if (isCancelled()) return;
        onPhase(switch (phase) {
          AsrLongFormClientPhase.uploading => AsrGenerationPhase.uploading,
          AsrLongFormClientPhase.polling => AsrGenerationPhase.polling,
        });
      },
      onLongFormUploaded: (mediaReference) =>
          updateAttempt((a) => a.copyWith(mediaReference: mediaReference)),
      onLongFormJobAccepted: (jobId, mediaReference) => updateAttempt(
        (a) => a.copyWith(jobId: jobId, mediaReference: mediaReference),
      ),
    );
  }
}
