/// Client-side duration and credits estimates shown before starting cloud ASR.
library;

import 'package:enjoy_player/features/ai/domain/models/asr_long_form_constants.dart';

/// Approximate cloud ASR credits per billed minute used for pre-flight display.
const int kEstimatedAsrCreditsPerMinute = 640;

/// Approximate ratio of processing time to media duration for short clips.
const double kEstimatedShortFormEtaRatio = 0.25;

/// Approximate ratio of processing time to media duration for long-form jobs.
const double kEstimatedLongFormEtaRatio = 0.12;

class AsrEstimate {
  const AsrEstimate({
    required this.durationSeconds,
    required this.estimatedSeconds,
    required this.estimatedCredits,
    required this.isLongForm,
  });

  final int durationSeconds;
  final int estimatedSeconds;
  final int estimatedCredits;
  final bool isLongForm;

  int get mediaMinutes =>
      durationSeconds <= 0 ? 0 : (durationSeconds / 60).round();
}

/// Computes an approximate processing ETA and credits estimate for a clip of
/// [durationSeconds].
AsrEstimate estimateAsrCostAndEta(int durationSeconds) {
  final safeDuration = durationSeconds < 0 ? 0 : durationSeconds;
  final isLongForm = safeDuration >= kLongFormMinDurationSeconds;

  final int estimatedSeconds;
  if (safeDuration == 0) {
    estimatedSeconds = 15;
  } else if (isLongForm) {
    estimatedSeconds = (safeDuration * kEstimatedLongFormEtaRatio)
        .round()
        .clamp(60, 1800);
  } else {
    estimatedSeconds = (safeDuration * kEstimatedShortFormEtaRatio)
        .round()
        .clamp(5, 180);
  }

  final billedMinutes = safeDuration == 0 ? 1 : (safeDuration / 60).ceil();
  final estimatedCredits = billedMinutes * kEstimatedAsrCreditsPerMinute;

  return AsrEstimate(
    durationSeconds: safeDuration,
    estimatedSeconds: estimatedSeconds,
    estimatedCredits: estimatedCredits,
    isLongForm: isLongForm,
  );
}
