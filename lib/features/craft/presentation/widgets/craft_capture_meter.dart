/// Shared level, elapsed-time, and cost helpers for Craft capture meters.
library;

const int craftCaptureLimitSeconds = 180;
const int craftNearLimitWarningSeconds = 20;
const int craftExtendHintRemainingSeconds = 30;
const int craftCostPillMinSeconds = 60;

double craftCaptureLevelFromDb(double amplitudeDb) =>
    ((amplitudeDb + 60) / 60).clamp(0.15, 1.0);

String formatCraftClock(int totalSeconds) {
  final secs = totalSeconds < 0 ? 0 : totalSeconds;
  final mins = secs ~/ 60;
  final rem = (secs % 60).toString().padLeft(2, '0');
  return '$mins:$rem';
}

String formatCraftCaptureElapsed(
  int elapsedTenths, {
  required bool isLimitReached,
  int maxSeconds = craftCaptureLimitSeconds,
}) {
  final cap = maxSeconds < 1 ? 1 : maxSeconds;
  final secs = isLimitReached ? cap : (elapsedTenths ~/ 10).clamp(0, cap);
  return '${formatCraftClock(secs)} / ${formatCraftClock(cap)}';
}

bool isCraftNearLimit(int elapsedSeconds, int maxSeconds) =>
    elapsedSeconds > 0 &&
    maxSeconds - elapsedSeconds <= craftNearLimitWarningSeconds;

bool shouldShowCraftExtendHint({
  required bool hasExtendedVoiceLimit,
  required int maxSeconds,
  required int elapsedSeconds,
}) =>
    !hasExtendedVoiceLimit &&
    maxSeconds <= craftCaptureLimitSeconds &&
    elapsedSeconds > 0 &&
    maxSeconds - elapsedSeconds <= craftExtendHintRemainingSeconds;

int estimateCraftLiveAsrCredits(int elapsedSeconds, int asrCreditsPerMinute) {
  if (elapsedSeconds <= craftCostPillMinSeconds || asrCreditsPerMinute <= 0) {
    return 0;
  }
  return ((elapsedSeconds / 60) * asrCreditsPerMinute).ceil();
}
