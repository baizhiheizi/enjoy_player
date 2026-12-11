import 'package:flutter_test/flutter_test.dart';

import 'package:enjoy_player/data/subtitle/transcript_line.dart';
import 'package:enjoy_player/features/player/application/echo_mode_provider.dart';
import 'package:enjoy_player/features/player/application/echo_window_resolver.dart';
import 'package:enjoy_player/features/player/domain/echo_window.dart';

EchoState _echo({
  bool active = true,
  int startLine = -1,
  int endLine = -1,
  double start = 10,
  double end = 14,
}) => EchoState(
  active: active,
  startLineIndex: startLine,
  endLineIndex: endLine,
  startTimeSeconds: start,
  endTimeSeconds: end,
);

void main() {
  group('resolveEchoWindow', () {
    test('inactive echo → null', () {
      expect(resolveEchoWindow(_echo(active: false)), isNull);
    });

    test('cached seconds win when no transcript is loaded', () {
      expect(resolveEchoWindow(_echo()), (start: 10, end: 14));
    });

    test('line bounds win over cached seconds', () {
      const lines = [
        TranscriptLine(text: 'a', startMs: 0, durationMs: 2000),
        TranscriptLine(text: 'b', startMs: 2000, durationMs: 3000),
        TranscriptLine(text: 'c', startMs: 5000, durationMs: 2500),
      ];
      expect(resolveEchoWindow(_echo(startLine: 0, endLine: 1), lines: lines), (
        start: 0,
        end: 5,
      ));
    });

    test('stale end index falls back to cached seconds', () {
      const lines = [TranscriptLine(text: 'a', startMs: 0, durationMs: 100)];
      expect(resolveEchoWindow(_echo(startLine: 0, endLine: 9), lines: lines), (
        start: 0,
        end: 14,
      ));
    });

    test('stale start index falls back to cached seconds', () {
      const lines = [
        TranscriptLine(text: 'a', startMs: 0, durationMs: 2000),
        TranscriptLine(text: 'b', startMs: 2000, durationMs: 3000),
      ];
      expect(
        resolveEchoWindow(
          _echo(startLine: 9, endLine: 1, start: 0, end: 14),
          lines: lines,
        ),
        (start: 0, end: 5),
      );
    });

    test('window is clamped to the media duration', () {
      expect(resolveEchoWindow(_echo(end: 30), durationSeconds: 20), (
        start: 10,
        end: 20,
      ));
    });

    test('non-positive duration is ignored', () {
      expect(resolveEchoWindow(_echo(end: 30), durationSeconds: 0), (
        start: 10,
        end: 30,
      ));
    });

    test('inverted window → null', () {
      expect(resolveEchoWindow(_echo(start: 14, end: 10)), isNull);
    });

    test('sub-minimum window is widened to the playable floor', () {
      expect(resolveEchoWindow(_echo(end: 10.01)), (
        start: 10,
        end: 10 + defaultEchoEndGuardSeconds + 0.02,
      ));
    });
  });
}
