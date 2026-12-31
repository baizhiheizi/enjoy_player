/// In-memory state for a single ASR generation pass.
///
/// Lives in [AsrGenerationController] only — never persisted. UI binds
/// to `AsyncValue<AsrGenerationJob?>` via Riverpod.
library;

import 'package:enjoy_player/core/errors/app_failure.dart';

enum AsrGenerationPhase {
  /// No job has been started for this `mediaId` (or the last result was cleared).
  idle,

  /// FFmpeg is extracting audio from a video source.
  extracting,

  /// Uploading recognition audio to Worker storage (Enjoy long-form).
  uploading,

  /// `AsrService.transcribe` is running (short-clip sync recognition).
  recognizing,

  /// Polling Enjoy long-form job status.
  polling,

  /// The resulting `TranscriptLine[]` is being upserted to Drift.
  persisting,

  /// Row written and primary updated. Terminal.
  success,

  /// Something failed (mapped to a friendly ARB key). Terminal.
  error,

  /// The user explicitly cancelled, or a newer job superseded this one.
  /// Terminal — the resulting row was **not** persisted.
  cancelled,
}

const Object _unset = Object();

class AsrGenerationJob {
  const AsrGenerationJob({
    required this.mediaId,
    required this.language,
    required this.phase,
    this.detectedLanguage,
    this.progress,
    this.errorMessage,
    this.creditsFailure,
    this.startedAt,
    this.completedAt,
    this.trackId,
    this.creditsCharged,
  });

  final String mediaId;

  /// BCP47 base tag the user chose (or the media row's stored language
  /// when not specified).
  final String language;

  /// Updated as the controller advances; null when [phase] is `idle` /
  /// `success` / `cancelled`.
  final AsrGenerationPhase phase;

  /// Populated after recognition completes (Enjoy path only).
  final String? detectedLanguage;

  /// Best-effort 0..1; null when not applicable.
  final double? progress;

  /// Localized, friendly error text — never a raw exception message.
  /// (SC-007 / FR-017.)
  final String? errorMessage;

  /// The credits rejection when [errorMessage] is a credits key, carried so
  /// the launcher can show the numbered message and the subscription CTA
  /// (spec 045). Null for every other failure.
  final CreditsFailure? creditsFailure;

  final DateTime? startedAt;
  final DateTime? completedAt;

  /// Resulting `enjoyTranscriptId` after the persist step. Used by the UI
  /// to confirm the new row is the active primary.
  final String? trackId;

  /// Credits charged for a completed Enjoy long-form job, when reported.
  final int? creditsCharged;

  AsrGenerationJob copyWith({
    AsrGenerationPhase? phase,
    Object? detectedLanguage = _unset,
    Object? progress = _unset,
    Object? errorMessage = _unset,
    Object? creditsFailure = _unset,
    Object? startedAt = _unset,
    Object? completedAt = _unset,
    Object? trackId = _unset,
    Object? creditsCharged = _unset,
  }) {
    return AsrGenerationJob(
      mediaId: mediaId,
      language: language,
      phase: phase ?? this.phase,
      detectedLanguage: identical(detectedLanguage, _unset)
          ? this.detectedLanguage
          : detectedLanguage as String?,
      progress: identical(progress, _unset)
          ? this.progress
          : (progress as num?)?.toDouble(),
      errorMessage: identical(errorMessage, _unset)
          ? this.errorMessage
          : errorMessage as String?,
      creditsFailure: identical(creditsFailure, _unset)
          ? this.creditsFailure
          : creditsFailure as CreditsFailure?,
      startedAt: identical(startedAt, _unset)
          ? this.startedAt
          : startedAt as DateTime?,
      completedAt: identical(completedAt, _unset)
          ? this.completedAt
          : completedAt as DateTime?,
      trackId: identical(trackId, _unset) ? this.trackId : trackId as String?,
      creditsCharged: identical(creditsCharged, _unset)
          ? this.creditsCharged
          : creditsCharged as int?,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AsrGenerationJob &&
          other.mediaId == mediaId &&
          other.language == language &&
          other.phase == phase &&
          other.detectedLanguage == detectedLanguage &&
          other.progress == progress &&
          other.errorMessage == errorMessage &&
          other.creditsFailure == creditsFailure &&
          other.startedAt == startedAt &&
          other.completedAt == completedAt &&
          other.trackId == trackId &&
          other.creditsCharged == creditsCharged;

  @override
  int get hashCode => Object.hash(
    mediaId,
    language,
    phase,
    detectedLanguage,
    progress,
    errorMessage,
    creditsFailure,
    startedAt,
    completedAt,
    trackId,
    creditsCharged,
  );
}
