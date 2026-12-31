/// Coordination helpers between [PlayerInteractions] and v2 transcript
/// highlight groups (toggle snap, group seeking, and Echo boundary locking).
library;

import 'package:enjoy_player/domain/transcript_line.dart';
import 'package:enjoy_player/features/player/application/echo_mode_provider.dart';
import 'package:enjoy_player/features/player/application/player_controller.dart';
import 'package:enjoy_player/features/transcript/application/media_highlights_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

MediaHighlightsState? activeHighlightsForSession(Ref ref) {
  final mediaId = ref.read(playerControllerProvider)?.mediaId;
  if (mediaId == null) return null;
  final provider = mediaHighlightsCtrlProvider(mediaId);
  if (!ref.read(provider.exists)) return null;
  final state = ref.read(provider);
  return state.isFilterActive ? state : null;
}

Future<void> seekToHighlightSegment({
  required Ref ref,
  required MediaHighlightSegment segment,
  required int groupIndex,
  required List<TranscriptLine> lines,
  required void Function() clearWordLoop,
}) async {
  final mediaId = ref.read(playerControllerProvider)?.mediaId;
  if (mediaId == null) return;
  final grounded = groundMediaHighlightSegments([segment], lines.length);
  if (grounded.isEmpty) return;
  final target = grounded.first;
  clearWordLoop();
  ref
      .read(mediaHighlightsCtrlProvider(mediaId).notifier)
      .selectGroup(groupIndex);
  final startSec = lines[target.startCueIndex].startSeconds;
  final endSec = lines[target.endCueIndex].endSeconds;
  final echo = ref.read(echoModeProvider);
  if (echo.active) {
    ref
        .read(echoModeProvider.notifier)
        .activate(
          startLineIndex: target.startCueIndex,
          endLineIndex: target.endCueIndex,
          startTimeSeconds: startSec,
          endTimeSeconds: endSec,
        );
    await ref
        .read(playerControllerProvider.notifier)
        .seekToSeconds(
          startSec,
          echoWindowForSeekClamp: (start: startSec, end: endSec),
        );
  } else {
    await ref.read(playerControllerProvider.notifier).seekToSeconds(startSec);
  }
  await ref.read(playerControllerProvider.notifier).play();
}

Future<bool> replayActiveHighlightIfFiltered({
  required Ref ref,
  required List<TranscriptLine> lines,
}) async {
  final highlights = activeHighlightsForSession(ref);
  final seg = highlights?.activeSegment;
  if (highlights == null || seg == null) return false;
  final echo = ref.read(echoModeProvider);
  final startSec = seg.startCueIndex < lines.length
      ? lines[seg.startCueIndex].startSeconds
      : seg.startSeconds;
  final endSec = seg.endCueIndex < lines.length
      ? lines[seg.endCueIndex].endSeconds
      : seg.endSeconds;
  await ref
      .read(playerControllerProvider.notifier)
      .seekToSeconds(
        startSec,
        echoWindowForSeekClamp: echo.active
            ? (start: startSec, end: endSec)
            : null,
      );
  await ref.read(playerControllerProvider.notifier).play();
  return true;
}

Future<HighlightToggleOutcome> toggleHighlightFilterForSession({
  required Ref ref,
  required List<TranscriptLine> primaryLines,
  List<TranscriptLine> secondaryLines = const [],
}) async {
  final session = ref.read(playerControllerProvider);
  if (session == null) return HighlightToggleOutcome.empty;
  final mediaId = session.mediaId;
  final provider = mediaHighlightsCtrlProvider(mediaId);
  final ctrl = ref.read(provider.notifier);
  ctrl.invalidateIfLinesChanged(primaryLines);
  final current = ref.read(provider);
  final echo = ref.read(echoModeProvider);

  if (current.filterEnabled) {
    final active = ctrl.disableFilter();
    if (active != null &&
        active.startCueIndex >= 0 &&
        active.startCueIndex < primaryLines.length) {
      final safeEnd = active.endCueIndex.clamp(
        active.startCueIndex,
        primaryLines.length - 1,
      );
      final startSec = primaryLines[active.startCueIndex].startSeconds;
      final endSec = primaryLines[safeEnd].endSeconds;
      if (echo.active) {
        ref
            .read(echoModeProvider.notifier)
            .activate(
              startLineIndex: active.startCueIndex,
              endLineIndex: safeEnd,
              startTimeSeconds: startSec,
              endTimeSeconds: endSec,
            );
      } else {
        await ref
            .read(playerControllerProvider.notifier)
            .seekToSeconds(startSec);
      }
    }
    return HighlightToggleOutcome.disabled;
  }

  if (current.isLoading) return HighlightToggleOutcome.loading;
  if (current.response == null) {
    final outcome = await ctrl.load(
      primaryLines: primaryLines,
      secondaryLines: secondaryLines,
      language: session.language,
    );
    if (outcome != HighlightToggleOutcome.enabled) return outcome;
  }

  final liveSession = ref.read(playerControllerProvider);
  final liveEcho = ref.read(echoModeProvider);
  final now = liveSession?.currentTimeSeconds ?? session.currentTimeSeconds;
  if (liveEcho.active) {
    final anchorCue = liveEcho.startLineIndex >= 0
        ? liveEcho.startLineIndex
        : 0;
    final snapped = ctrl.enableFilterAtCue(
      anchorCue,
      lineCount: primaryLines.length,
    );
    if (snapped == null) return HighlightToggleOutcome.empty;
    final startSec = primaryLines[snapped.startCueIndex].startSeconds;
    final endSec = primaryLines[snapped.endCueIndex].endSeconds;
    ref
        .read(echoModeProvider.notifier)
        .activate(
          startLineIndex: snapped.startCueIndex,
          endLineIndex: snapped.endCueIndex,
          startTimeSeconds: startSec,
          endTimeSeconds: endSec,
        );
    if (now < startSec || now >= endSec) {
      await ref
          .read(playerControllerProvider.notifier)
          .seekToSeconds(
            startSec,
            echoWindowForSeekClamp: (start: startSec, end: endSec),
          );
    }
    return HighlightToggleOutcome.enabled;
  }

  final snapped = ctrl.enableFilterAtTime(now, lineCount: primaryLines.length);
  if (snapped == null) return HighlightToggleOutcome.empty;
  final nowMs = (now * 1000).round();
  if (!snapped.containsMs(nowMs)) {
    final startSec = primaryLines[snapped.startCueIndex].startSeconds;
    await ref.read(playerControllerProvider.notifier).seekToSeconds(startSec);
  }
  return HighlightToggleOutcome.enabled;
}
