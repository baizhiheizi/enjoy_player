/// Shared resolution of an active echo region to its effective playback
/// window, used by both enforcement and loop-clip export.
library;

import 'package:enjoy_player/data/subtitle/transcript_line.dart';
import 'package:enjoy_player/features/player/application/echo_mode_provider.dart';
import 'package:enjoy_player/features/player/domain/echo_window.dart';

/// Resolves [echo] against [lines] and [durationSeconds]: a line index in
/// range takes that line's bounds, falling back per-index to the seconds
/// cached on [echo]; the result is normalized (inactive or inverted windows
/// return `null`, the rest is clamped to the duration and widened to the
/// minimum playable length).
EchoWindow? resolveEchoWindow(
  EchoState echo, {
  List<TranscriptLine>? lines,
  double? durationSeconds,
}) {
  final startSeconds =
      _lineStartSeconds(lines, echo.startLineIndex) ?? echo.startTimeSeconds;
  final endSeconds =
      _lineEndSeconds(lines, echo.endLineIndex) ?? echo.endTimeSeconds;
  return normalizeEchoWindow((
    active: echo.active,
    startTimeSeconds: startSeconds,
    endTimeSeconds: endSeconds,
    durationSeconds: durationSeconds != null && durationSeconds > 0
        ? durationSeconds
        : null,
  ));
}

double? _lineStartSeconds(List<TranscriptLine>? lines, int index) {
  if (lines == null || index < 0 || index >= lines.length) return null;
  return lines[index].startSeconds;
}

double? _lineEndSeconds(List<TranscriptLine>? lines, int index) {
  if (lines == null || index < 0 || index >= lines.length) return null;
  return lines[index].endSeconds;
}
