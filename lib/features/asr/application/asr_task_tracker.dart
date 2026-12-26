/// Analytics lifecycle tracker for a single ASR generation pass.
library;

import 'package:enjoy_player/core/analytics/analytics.dart';
import 'package:enjoy_player/core/analytics/analytics_events.dart';

final class AsrTaskTracker {
  AsrTaskTracker({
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
