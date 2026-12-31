/// Line-level controls: prev / next / replay / echo toggle (maps web `usePlayerControls`).
library;

import 'package:enjoy_player/domain/subtitle/current_transcript_word.dart';
import 'package:enjoy_player/domain/subtitle/transcript_cue_lookup.dart';
import 'package:enjoy_player/domain/transcript_line.dart';
import 'package:enjoy_player/features/player/application/echo_mode_provider.dart';
import 'package:enjoy_player/features/player/application/playback_session_persister.dart';
import 'package:enjoy_player/features/player/application/player_controller.dart';
import 'package:enjoy_player/features/player/application/player_highlight_interactions.dart';
import 'package:enjoy_player/features/player/application/player_lens_provider.dart';
import 'package:enjoy_player/features/player/application/word_practice_session.dart';
import 'package:enjoy_player/features/player/domain/playback_session.dart';
import 'package:enjoy_player/features/player/domain/player_lens.dart';
import 'package:enjoy_player/features/player/domain/transport_decisions.dart';
import 'package:enjoy_player/features/transcript/application/media_highlights_controller.dart';
import 'package:enjoy_player/features/transcript/application/transcript_blur_mode_provider.dart';
import 'package:enjoy_player/features/transcript/application/transcript_lines_provider.dart';
import 'package:enjoy_player/features/transcript/application/transcript_repository_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'player_interactions.g.dart';

/// Builds the line-control service.
///
/// A state-less service (issue #668): [PlayerInteractions] holds a lines cache
/// but exposes no provider state, so it is handed out by a plain keepAlive
/// [Provider] rather than a `build() => 0` notifier wearing dummy state.
@Riverpod(keepAlive: true)
PlayerInteractions playerInteractions(Ref ref) => PlayerInteractions(ref);

/// Target line index for [PlayerInteractions.nextLine].
///
/// When echo is active, follow the echo segment ([EchoState.endLineIndex]), not
/// [currentTimeSeconds]. Playback can sit on the cue after the segment (exclusive
/// end boundary) while the UI still shows the previous line as the echo region.
int nextLineNavigationIndex({
  required EchoState echo,
  required List<TranscriptLine> lines,
  required double currentTimeSeconds,
}) {
  if (echo.active && echo.endLineIndex >= 0) {
    final next = echo.endLineIndex + 1;
    return next < lines.length ? next : lines.length - 1;
  }
  final idx = indexOfActiveLine(lines, currentTimeSeconds);
  return idx < lines.length - 1 ? idx + 1 : lines.length - 1;
}

/// Target line index for [PlayerInteractions.prevLine] (same echo anchoring rules).
int prevLineNavigationIndex({
  required EchoState echo,
  required List<TranscriptLine> lines,
  required double currentTimeSeconds,
}) {
  if (echo.active && echo.startLineIndex >= 0) {
    final prev = echo.startLineIndex - 1;
    return prev > 0 ? prev : 0;
  }
  final idx = indexOfActiveLine(lines, currentTimeSeconds);
  return idx > 0 ? idx - 1 : 0;
}

/// Transcript line Echo anchors to, with its index in the timeline.
typedef _EchoAnchor = ({TranscriptLine line, int index});

/// Line-level controls service: prev / next / replay / echo toggle (maps web
/// `usePlayerControls`).
///
/// Holds no provider state and no cache of its own.
///
/// The JSON decode is memoized on row identity + content hash in the
/// timeline codec (issue #766) — the issue-#659 re-segmentation guard is the
/// codec's concern now. What is deliberately NOT memoized here anymore is
/// the row fetch: every `_lines()` call resolves the active transcript row
/// (three indexed lookups) before hitting the codec. The old in-class cache
/// memoized both halves; the decode half moved to the codec, and the fetch
/// half was judged not worth a second cache — it runs once per user
/// line-control action, not per frame, and its correctness never depended
/// on the cache (the content hash did, and still does).
class PlayerInteractions {
  PlayerInteractions(this.ref);

  final Ref ref;

  Future<List<TranscriptLine>> _lines() async {
    final mediaId = ref.read(playerControllerProvider)?.mediaId;
    if (mediaId == null) return const [];

    // Prefer already-loaded in-memory lines when a watcher keeps the provider
    // warm so hotkeys/taps avoid three SQLite lookups and a timeline scan.
    final linesProvider = transcriptLinesForMediaProvider(mediaId);
    if (ref.read(linesProvider.exists)) {
      final cached = ref.read(linesProvider).value;
      if (cached != null) return cached;
    }

    final row = await ref
        .read(transcriptRepositoryProvider)
        .primaryTranscriptRowForMedia(mediaId);
    if (row == null) return const [];
    return ref.read(transcriptRepositoryProvider).linesForRow(row);
  }

  Future<void> seekToHighlightGroup(int groupIndex) async {
    final lines = await _lines();
    if (lines.isEmpty) return;
    final highlights = activeHighlightsForSession(ref);
    if (highlights == null) return;
    final clamped = groupIndex.clamp(0, highlights.segments.length - 1);
    await seekToHighlightSegment(
      ref: ref,
      segment: highlights.segments[clamped],
      groupIndex: clamped,
      lines: lines,
      clearWordLoop: _clearWordLoop,
    );
  }

  Future<HighlightToggleOutcome> toggleHighlightFilter({
    required List<TranscriptLine> primaryLines,
    List<TranscriptLine> secondaryLines = const [],
  }) => toggleHighlightFilterForSession(
    ref: ref,
    primaryLines: primaryLines,
    secondaryLines: secondaryLines,
  );

  Future<void> prevLine() async {
    final lines = await _lines();
    if (lines.isEmpty) return;
    final session = ref.read(playerControllerProvider);
    if (session == null) return;
    final highlights = activeHighlightsForSession(ref);
    if (highlights != null) {
      if (highlights.atFirstGroup) return;
      final prevGroup = highlights.activeGroupIndex - 1;
      await seekToHighlightSegment(
        ref: ref,
        segment: highlights.segments[prevGroup],
        groupIndex: prevGroup,
        lines: lines,
        clearWordLoop: _clearWordLoop,
      );
      return;
    }
    final echo = ref.read(echoModeProvider);
    final prev = prevLineNavigationIndex(
      echo: echo,
      lines: lines,
      currentTimeSeconds: session.currentTimeSeconds,
    );
    await _seekLine(lines[prev], prev);
  }

  Future<void> nextLine() async {
    final lines = await _lines();
    if (lines.isEmpty) return;
    final session = ref.read(playerControllerProvider);
    if (session == null) return;
    final highlights = activeHighlightsForSession(ref);
    if (highlights != null) {
      if (highlights.atLastGroup) return;
      final nextGroup = highlights.activeGroupIndex + 1;
      await seekToHighlightSegment(
        ref: ref,
        segment: highlights.segments[nextGroup],
        groupIndex: nextGroup,
        lines: lines,
        clearWordLoop: _clearWordLoop,
      );
      return;
    }
    final echo = ref.read(echoModeProvider);
    final next = nextLineNavigationIndex(
      echo: echo,
      lines: lines,
      currentTimeSeconds: session.currentTimeSeconds,
    );
    await _seekLine(lines[next], next);
  }

  Future<void> replayLine() async {
    final lines = await _lines();
    final session = ref.read(playerControllerProvider);
    if (session == null || lines.isEmpty) return;
    if (await replayActiveHighlightIfFiltered(ref: ref, lines: lines)) return;
    final echo = ref.read(echoModeProvider);
    final idx = indexOfActiveLine(lines, session.currentTimeSeconds);
    final activeLineStart = idx >= 0
        ? lines[idx].startSeconds
        : session.currentTimeSeconds;
    final target = decideReplayTarget(
      echoActive: echo.active,
      echoStartTimeSeconds: echo.startTimeSeconds,
      activeLineStartSeconds: activeLineStart,
    );
    final seconds = switch (target) {
      ReplayToEchoStart(:final timeSeconds) => timeSeconds,
      ReplayToLineStart(:final timeSeconds) => timeSeconds,
    };
    await ref.read(playerControllerProvider.notifier).seekToSeconds(seconds);
    await ref.read(playerControllerProvider.notifier).play();
  }

  void _clearWordLoop() {
    final mediaId = ref.read(playerControllerProvider)?.mediaId;
    if (mediaId == null) return;
    if (!ref.read(wordPracticeSessionProvider(mediaId).exists)) return;
    ref.read(wordPracticeSessionProvider(mediaId).notifier).clearLoop();
  }

  /// Resolves the transcript line the playhead sits on, for Echo activation.
  ///
  /// Returns `null` when there is no line to anchor Echo to: no transcript at
  /// all, or a playhead outside every line while [fallbackToFirstLine] is off.
  /// [fallbackToFirstLine] is the explicit no-active-line policy — the lens
  /// switches anchor Echo to the first line, [toggleEcho] leaves it off.
  Future<_EchoAnchor?> _resolveEchoAnchor(
    PlaybackSession session, {
    required bool fallbackToFirstLine,
  }) async {
    final lines = await _lines();
    if (lines.isEmpty) return null;
    final idx = indexOfActiveLine(lines, session.currentTimeSeconds);
    if (idx < 0) {
      if (!fallbackToFirstLine) return null;
      return (line: lines.first, index: 0);
    }
    return (line: lines[idx], index: idx);
  }

  Future<void> _activateEchoOnLineOrGroup({
    required TranscriptLine line,
    required int index,
    List<TranscriptLine>? lines,
  }) async {
    final highlights = activeHighlightsForSession(ref);
    final seg = highlights?.activeSegment;
    if (highlights != null && seg != null) {
      final resolvedLines = lines ?? await _lines();
      if (seg.startCueIndex >= 0 && seg.endCueIndex < resolvedLines.length) {
        ref
            .read(echoModeProvider.notifier)
            .activate(
              startLineIndex: seg.startCueIndex,
              endLineIndex: seg.endCueIndex,
              startTimeSeconds: resolvedLines[seg.startCueIndex].startSeconds,
              endTimeSeconds: resolvedLines[seg.endCueIndex].endSeconds,
            );
        return;
      }
    }
    ref.read(echoModeProvider.notifier).activateAtLine(line, index);
  }

  /// Activates Echo on the resolved anchor (see [_resolveEchoAnchor]) when
  /// Echo is inactive; returns the resolved anchor or `null` when no line can
  /// anchor Echo.
  Future<_EchoAnchor?> _ensureEchoAnchored(
    PlaybackSession session, {
    required bool fallbackToFirstLine,
  }) async {
    final anchor = await _resolveEchoAnchor(
      session,
      fallbackToFirstLine: fallbackToFirstLine,
    );
    if (anchor != null && !ref.read(echoModeProvider).active) {
      await _activateEchoOnLineOrGroup(line: anchor.line, index: anchor.index);
    }
    return anchor;
  }

  /// Seeks to [seconds] and resumes playback, retargeting Echo onto [line]
  /// (or its enclosing highlight segment when filtered) when Echo is active.
  Future<void> _seekWithEchoRetarget({
    required double seconds,
    required TranscriptLine line,
    required int lineIndex,
  }) async {
    final echo = ref.read(echoModeProvider);
    if (echo.active) {
      final highlights = activeHighlightsForSession(ref);
      if (highlights != null) {
        final segIdx = highlights.segmentIndexForCue(lineIndex);
        if (segIdx >= 0) {
          final lines = await _lines();
          await seekToHighlightSegment(
            ref: ref,
            segment: highlights.segments[segIdx],
            groupIndex: segIdx,
            lines: lines,
            clearWordLoop: _clearWordLoop,
          );
          return;
        }
      }
      ref.read(echoModeProvider.notifier).activateAtLine(line, lineIndex);
      await ref
          .read(playerControllerProvider.notifier)
          .seekToSeconds(
            seconds,
            echoWindowForSeekClamp: (
              start: line.startSeconds,
              end: line.endSeconds,
            ),
          );
    } else {
      await ref.read(playerControllerProvider.notifier).seekToSeconds(seconds);
    }
    await ref.read(playerControllerProvider.notifier).play();
  }

  Future<void> _seekLine(TranscriptLine line, int index) async {
    _clearWordLoop();
    await _seekWithEchoRetarget(
      seconds: line.startSeconds,
      line: line,
      lineIndex: index,
    );
  }

  Future<void> toggleEcho() async {
    final session = ref.read(playerControllerProvider);
    if (session == null) return;
    final blur = ref.read(transcriptBlurModeProvider);
    final echo = ref.read(echoModeProvider);

    if (blur) {
      ref.read(transcriptBlurModeProvider.notifier).deactivate();
      await _ensureEchoAnchored(session, fallbackToFirstLine: false);
      await _persistSession(session);
      return;
    }

    if (echo.active) {
      ref.read(echoModeProvider.notifier).deactivate();
      await _persistSession(session);
      return;
    }

    final anchor = await _resolveEchoAnchor(
      session,
      fallbackToFirstLine: false,
    );
    if (anchor == null) return;
    await _activateEchoOnLineOrGroup(line: anchor.line, index: anchor.index);
    await _persistSession(session);
  }

  /// Toggles the Dictate lens (hide text) for the open media; turning it on
  /// activates or preserves the Echo loop region.
  Future<void> toggleBlur() async {
    final session = ref.read(playerControllerProvider);
    if (session == null) return;
    final blur = ref.read(transcriptBlurModeProvider);
    if (blur) {
      ref.read(transcriptBlurModeProvider.notifier).deactivate();
    } else {
      final anchor = await _ensureEchoAnchored(
        session,
        fallbackToFirstLine: true,
      );
      if (anchor == null) return;
      ref.read(transcriptBlurModeProvider.notifier).activate();
    }
    await _persistSession(session);
  }

  /// Switches to [lens]; the lenses are exclusive.
  Future<void> selectLens(PlayerLens lens) async {
    final current = ref.read(playerLensProvider);
    if (current == lens) return;
    final session = ref.read(playerControllerProvider);
    if (session == null) return;

    switch (lens) {
      case PlayerLens.listen:
        if (ref.read(transcriptBlurModeProvider)) {
          ref.read(transcriptBlurModeProvider.notifier).deactivate();
        }
        if (ref.read(echoModeProvider).active) {
          ref.read(echoModeProvider.notifier).deactivate();
        }
        await _persistSession(session);
      case PlayerLens.echo:
        if (ref.read(transcriptBlurModeProvider)) {
          ref.read(transcriptBlurModeProvider.notifier).deactivate();
        }
        await _ensureEchoAnchored(session, fallbackToFirstLine: true);
        await _persistSession(session);
      case PlayerLens.dictate:
        await _ensureEchoAnchored(session, fallbackToFirstLine: true);
        if (!ref.read(transcriptBlurModeProvider)) {
          ref.read(transcriptBlurModeProvider.notifier).activate();
        }
        await _persistSession(session);
    }
  }

  Future<void> _persistSession(PlaybackSession session) => ref
      .read(playbackSessionPersisterProvider)
      .writeNow(
        mediaId: session.mediaId,
        dexieTargetType: session.dexieTargetType,
        session: session,
      );

  /// Applies [resize] to the Echo region once Echo is active, lines exist,
  /// and highlights group locking is off.
  Future<void> _resizeEcho(
    void Function(List<TranscriptLine> lines) resize,
  ) async {
    if (activeHighlightsForSession(ref) != null) return;
    final echo = ref.read(echoModeProvider);
    if (!echo.active) return;
    final lines = await _lines();
    if (lines.isEmpty) return;
    resize(lines);
  }

  Future<void> expandEchoBackward() => _resizeEcho(
    (lines) => ref.read(echoModeProvider.notifier).expandEchoBackward(lines),
  );

  Future<void> expandEchoForward() => _resizeEcho(
    (lines) => ref.read(echoModeProvider.notifier).expandEchoForward(lines),
  );

  Future<void> shrinkEchoBackward() => _resizeEcho(
    (lines) => ref.read(echoModeProvider.notifier).shrinkEchoBackward(lines),
  );

  Future<void> shrinkEchoForward() => _resizeEcho(
    (lines) => ref.read(echoModeProvider.notifier).shrinkEchoForward(lines),
  );

  Future<void> seekToProgressFraction(double fraction) async {
    final session = ref.read(playerControllerProvider);
    if (session == null) return;
    final timeSeconds = decideProgressSeekTime(
      fraction: fraction,
      durationSeconds: session.durationSeconds,
    );
    if (timeSeconds == null) return;
    _clearWordLoop();
    await ref
        .read(playerControllerProvider.notifier)
        .seekToSeconds(timeSeconds);
  }

  Future<void> seekToLine(TranscriptLine line, int index) async {
    await _seekLine(line, index);
  }

  /// Seek to a timed word's media start. Echo already on retargets echo to
  /// [line] (same as line tap) but lands on the word, not the line start.
  Future<void> seekToWord(
    TranscriptLine line,
    int lineIndex,
    int wordIndex, {
    bool keepLoop = false,
  }) async {
    final window = wordMediaWindowMs(line, wordIndex);
    if (window == null) {
      await _seekLine(line, lineIndex);
      return;
    }
    final session = ref.read(playerControllerProvider);
    if (session == null) return;
    final mediaId = session.mediaId;
    final practice = ref.read(wordPracticeSessionProvider(mediaId).notifier);
    if (!keepLoop) practice.clearLoop();
    practice.chooseWord(lineIndex: lineIndex, wordIndex: wordIndex);
    final seconds = window.startMs / 1000.0;
    await _seekWithEchoRetarget(
      seconds: seconds,
      line: line,
      lineIndex: lineIndex,
    );
  }
}
