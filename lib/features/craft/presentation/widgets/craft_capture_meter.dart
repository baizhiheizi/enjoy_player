/// Shared level and elapsed-time formatting for live Craft capture meters.
library;

const int craftCaptureLimitSeconds = 60;

double craftCaptureLevelFromDb(double amplitudeDb) =>
    ((amplitudeDb + 60) / 60).clamp(0.15, 1.0).toDouble();

String formatCraftCaptureElapsed(
  int elapsedTenths, {
  required bool isLimitReached,
}) {
  final secs = isLimitReached
      ? craftCaptureLimitSeconds
      : (elapsedTenths ~/ 10).clamp(0, craftCaptureLimitSeconds);
  final mins = secs ~/ 60;
  final rem = (secs % 60).toString().padLeft(2, '0');
  return '$mins:$rem / 1:00';
}
