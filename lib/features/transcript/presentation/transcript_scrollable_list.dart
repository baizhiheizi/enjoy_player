/// Scrollable transcript list with auto-scroll (active cue, or echo block in echo mode).
library;

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/transcript/transcript_density.dart';
import 'package:enjoy_player/domain/transcript_line.dart';
import 'package:enjoy_player/features/player/application/display_position_provider.dart';
import 'package:enjoy_player/features/player/application/echo_mode_provider.dart';
import 'package:enjoy_player/features/player/application/player_state_providers.dart';
import 'package:enjoy_player/features/shadow_reading/application/echo_practice_session.dart';
import 'package:enjoy_player/features/transcript/application/auto_translate_controller.dart';
import 'package:enjoy_player/features/transcript/application/auto_translate_display_providers.dart';
import 'package:enjoy_player/features/transcript/application/auto_translate_line_request_policy.dart';
import 'package:enjoy_player/features/transcript/application/echo_region_bounds.dart';
import 'package:enjoy_player/features/transcript/application/media_highlights_controller.dart';
import 'package:enjoy_player/features/transcript/application/transcript_blur_mode_provider.dart';
import 'package:enjoy_player/features/transcript/application/transcript_line_alignment.dart';
import 'package:enjoy_player/features/transcript/application/transcript_line_recording_counts_provider.dart';
import 'package:enjoy_player/features/transcript/application/transcript_lines_provider.dart';
import 'package:enjoy_player/features/transcript/application/transcript_playback_highlight_provider.dart';
import 'package:enjoy_player/features/transcript/application/transcript_virtual_items.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_auto_scroll_controller.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_line_item_builder.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_line_pipeline.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Off-screen pre-build window for the transcript list (px above + below the
/// viewport).
const double kTranscriptScrollCacheExtentPx = 1400;

/// Shrunk pre-build window while blur practice mode is on (issue #810 G):
/// every cached blurred cue is a GPU saveLayer, and cached blurred text is
/// unreadable until revealed anyway.
const double kTranscriptBlurPracticeCacheExtentPx = 200;

class TranscriptScrollableList extends ConsumerStatefulWidget {
  const TranscriptScrollableList({
    required this.mediaId,
    required this.lines,
    super.key,
  });

  final String mediaId;
  final List<TranscriptLine> lines;

  @override
  ConsumerState<TranscriptScrollableList> createState() =>
      _TranscriptScrollableListState();
}

class _TranscriptScrollableListState
    extends ConsumerState<TranscriptScrollableList> {
  late final TranscriptAutoScrollController _autoScroll =
      TranscriptAutoScrollController(
        isMounted: () => mounted,
        ref: () => ref,
        context: () => context,
        mediaId: () => widget.mediaId,
        lineCount: () => widget.lines.length,
      );

  List<TranscriptVirtualItem> _cachedVirtualItems = const [];
  List<TranscriptLine>? _cachedLinesRef;
  EchoState? _cachedEchoForItems;
  bool _cachedHighlightFilter = false;
  int _cachedActiveGroupIndex = 0;
  List<MediaHighlightSegment>? _cachedSegmentsForItems;

  List<MediaHighlightSegment>? _cachedRawSegmentsRef;
  int _cachedSegmentLineCount = -1;
  List<MediaHighlightSegment> _cachedGroundedSegments = const [];
  Set<int> _cachedHighlightedCueIndexes = const <int>{};

  TranscriptSecondaryMatcher? _secondaryMatcher;
  List<TranscriptLine>? _cachedSecondaryRef;

  @override
  void dispose() {
    _autoScroll.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(TranscriptScrollableList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mediaId != widget.mediaId) {
      _autoScroll.resetForMediaChange();
      _cachedVirtualItems = const [];
      _cachedLinesRef = null;
      _cachedEchoForItems = null;
      _cachedHighlightFilter = false;
      _cachedActiveGroupIndex = 0;
      _cachedSegmentsForItems = null;
      _cachedRawSegmentsRef = null;
      _cachedSegmentLineCount = -1;
      _cachedGroundedSegments = const [];
      _cachedHighlightedCueIndexes = const <int>{};
      _secondaryMatcher = null;
      _cachedSecondaryRef = null;
    } else if (!identical(oldWidget.lines, widget.lines)) {
      final mediaId = widget.mediaId;
      final nextLines = widget.lines;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || widget.mediaId != mediaId) return;
        final provider = mediaHighlightsCtrlProvider(mediaId);
        if (!ref.read(provider.exists)) return;
        ref.read(provider.notifier).invalidateIfLinesChanged(nextLines);
      });
    }
  }

  ({List<MediaHighlightSegment> segments, Set<int> cueIndexes})
  _groundedHighlights(List<MediaHighlightSegment> rawSegments) {
    if (identical(rawSegments, _cachedRawSegmentsRef) &&
        widget.lines.length == _cachedSegmentLineCount) {
      return (
        segments: _cachedGroundedSegments,
        cueIndexes: _cachedHighlightedCueIndexes,
      );
    }
    final grounded = groundMediaHighlightSegments(
      rawSegments,
      widget.lines.length,
    );
    final cues = <int>{
      for (final seg in grounded)
        for (var i = seg.startCueIndex; i <= seg.endCueIndex; i++) i,
    };
    _cachedRawSegmentsRef = rawSegments;
    _cachedSegmentLineCount = widget.lines.length;
    _cachedGroundedSegments = grounded;
    _cachedHighlightedCueIndexes = cues;
    return (segments: grounded, cueIndexes: cues);
  }

  List<TranscriptVirtualItem> _virtualItems(
    EchoState echo, {
    required List<MediaHighlightSegment> highlightSegments,
    required bool highlightFilterEnabled,
    required int activeGroupIndex,
  }) {
    if (!identical(widget.lines, _cachedLinesRef) ||
        _cachedEchoForItems == null ||
        _cachedEchoForItems! != echo ||
        _cachedHighlightFilter != highlightFilterEnabled ||
        _cachedActiveGroupIndex != activeGroupIndex ||
        !identical(highlightSegments, _cachedSegmentsForItems)) {
      _cachedLinesRef = widget.lines;
      _cachedEchoForItems = echo;
      _cachedHighlightFilter = highlightFilterEnabled;
      _cachedActiveGroupIndex = activeGroupIndex;
      _cachedSegmentsForItems = highlightSegments;
      _cachedVirtualItems = buildTranscriptVirtualItems(
        widget.lines,
        echo,
        highlightSegments: highlightSegments,
        highlightFilterEnabled: highlightFilterEnabled,
        activeGroupIndex: activeGroupIndex,
      );
    }
    return _cachedVirtualItems;
  }

  TranscriptSecondaryMatcher _matcherFor(List<TranscriptLine> secondary) {
    if (!identical(secondary, _cachedSecondaryRef) ||
        _secondaryMatcher == null) {
      _cachedSecondaryRef = secondary;
      _secondaryMatcher = TranscriptSecondaryMatcher.from(secondary);
    }
    return _secondaryMatcher!;
  }

  @override
  Widget build(BuildContext context) {
    final echoBounds = ref.watch(
      echoModeProvider.select(
        (e) => (
          active: e.active,
          startLineIndex: e.startLineIndex,
          endLineIndex: e.endLineIndex,
        ),
      ),
    );
    final echo =
        activeEchoForTranscript(
          EchoState(
            active: echoBounds.active,
            startLineIndex: echoBounds.startLineIndex,
            endLineIndex: echoBounds.endLineIndex,
            startTimeSeconds: -1,
            endTimeSeconds: -1,
          ),
          widget.lines.length,
        ) ??
        EchoState.inactive;
    final recordingTake = ref.watch(
      echoPracticeSessionProvider.select((s) => s.isRecordingActive),
    );
    final rawActiveCue = ref.watch(activeCueIndexProvider(widget.mediaId));
    final beforeFirstCue =
        !echo.active &&
        rawActiveCue < 0 &&
        widget.lines.isNotEmpty &&
        ref.watch(
          displayPositionProvider.select(
            (pos) => switch (pos) {
              AsyncData(:final value) =>
                value.inMilliseconds / 1000.0 < widget.lines.first.startSeconds,
              _ => true,
            },
          ),
        );
    final hasActiveCue = rawActiveCue >= 0 || beforeFirstCue;
    final playing = ref.watch(playerIsPlayingProvider).value ?? false;
    final density = transcriptDensityOf(context);
    final secondaryAsync = ref.watch(
      secondaryTranscriptLinesForMediaProvider(widget.mediaId),
    );
    final secondaryLines = secondaryAsync.value ?? <TranscriptLine>[];
    final secondaryMatcher = _matcherFor(secondaryLines);
    final autoTranslate = ref.watch(
      autoTranslateDisplayStateProvider(widget.mediaId),
    );
    final autoTranslateActive = autoTranslate.active;
    final l10n = AppLocalizations.of(context);
    final blurPractice = ref.watch(transcriptBlurModeProvider);
    final highlights = ref.watch(
      mediaHighlightsCtrlProvider(widget.mediaId).select(
        (s) => (
          filterEnabled: s.filterEnabled,
          segments: s.segments,
          activeGroupIndex: s.activeGroupIndex,
          noteExpanded: s.noteExpanded,
        ),
      ),
    );
    final grounded = _groundedHighlights(highlights.segments);
    final highlightFilterActive =
        highlights.filterEnabled && grounded.segments.isNotEmpty;
    final activeGroupIndex = grounded.segments.isEmpty
        ? 0
        : highlights.activeGroupIndex.clamp(0, grounded.segments.length - 1);
    final items = _virtualItems(
      echo,
      highlightSegments: grounded.segments,
      highlightFilterEnabled: highlightFilterActive,
      activeGroupIndex: activeGroupIndex,
    );
    final lineRecordingCounts = ref.watch(
      transcriptLineRecordingCountsProvider(widget.mediaId),
    );

    final autoTranslateCtrl = ref.read(
      autoTranslateCtrlProvider(widget.mediaId),
    );

    final scope = TranscriptListItemScope(
      ref: ref,
      scroll: _autoScroll,
      mediaId: widget.mediaId,
      lines: widget.lines,
      echo: echo,
      hasActiveCue: hasActiveCue,
      readyCueZero: beforeFirstCue,
      recordingTake: recordingTake,
      blurPractice: blurPractice,
      highlightFilterActive: highlightFilterActive,
      highlightGroupCount: grounded.segments.length,
      activeHighlightGroupIndex: activeGroupIndex,
      highlightNoteExpanded: highlights.noteExpanded,
      highlightedCueIndexes: grounded.cueIndexes,
      secondaryLines: secondaryLines,
      secondaryMatcher: secondaryMatcher,
      tiles: TranscriptLineTileScope(
        ref: ref,
        mediaId: widget.mediaId,
        lines: widget.lines,
        secondaryLines: secondaryLines,
        matcher: secondaryMatcher,
        autoTranslateActive: autoTranslateActive,
        sourceLanguage: autoTranslate.sourceLanguage,
        targetLanguage: autoTranslate.targetLanguage,
        autoTranslateCtrl: autoTranslateCtrl,
        l10n: l10n,
        requestScope: AutoTranslateRequestScope.viewport,
        anchorLineIndex: () => ref.read(activeCueIndexProvider(widget.mediaId)),
        alternateAnchorLineIndex: _autoScroll.scrollFocusLineIndex,
        recheckBeforeRequest: true,
        isMounted: _autoScroll.isMounted,
      ),
      lineRecordingCounts: lineRecordingCounts,
      density: density,
    );

    ref.listen(activeCueIndexProvider(widget.mediaId), (prev, next) {
      if (prev == next) return;
      final echoNow = ref.read(echoModeProvider);
      if (echoNow.active &&
          (next < echoNow.startLineIndex || next > echoNow.endLineIndex)) {
        return;
      }
      if (next >= 0 &&
          !echoNow.active &&
          ref
              .read(mediaHighlightsCtrlProvider(widget.mediaId))
              .isFilterActive) {
        ref
            .read(mediaHighlightsCtrlProvider(widget.mediaId).notifier)
            .syncGroupForCue(next);
      }
      if (prev == null || (next - prev).abs() > 1) {
        _autoScroll.resumeAutoFollow();
      }
      _autoScroll.scheduleScrollIntoView(force: true);
    });
    ref.listen(playerIsPlayingProvider, (_, _) {
      _autoScroll.scheduleScrollIntoView(force: true);
    });
    ref.listen(
      echoModeProvider.select(
        (e) => (e.active, e.startLineIndex, e.endLineIndex),
      ),
      (prev, next) {
        if (prev == next) return;
        _autoScroll.resumeAutoFollow();
        _autoScroll.scheduleScrollIntoView(force: true);
      },
    );

    final t = EnjoyThemeTokens.of(context);
    final list = NotificationListener<ScrollNotification>(
      onNotification: _autoScroll.handleScrollNotification,
      child: ListView.builder(
        scrollCacheExtent: ScrollCacheExtent.pixels(
          blurPractice
              ? kTranscriptBlurPracticeCacheExtentPx
              : kTranscriptScrollCacheExtentPx,
        ),
        controller: _autoScroll.scrollController,
        padding: EdgeInsets.fromLTRB(
          density.listHorizontalPadding,
          density.listVerticalPadding,
          density.listHorizontalPadding,
          density.listVerticalPadding + MediaQuery.paddingOf(context).bottom,
        ),
        itemCount: items.length,
        findChildIndexCallback: (key) =>
            _findTranscriptVirtualItemIndex(key, items, echo),
        itemBuilder: (context, index) =>
            buildTranscriptListItem(context, scope, items[index]),
      ),
    );

    return Semantics(
      explicitChildNodes: true,
      label:
          AppLocalizations.of(context)?.transcriptAccessibilityTranscriptList ??
          'Transcript',
      child: Stack(
        fit: StackFit.expand,
        children: [
          list,
          if (playing && !echo.active)
            ValueListenableBuilder<bool>(
              valueListenable: _autoScroll.autoScrollSuppressed,
              builder: (context, suppressed, _) {
                if (!suppressed) return const SizedBox.shrink();
                return Positioned(
                  left: 0,
                  right: 0,
                  bottom: MediaQuery.paddingOf(context).bottom + 14,
                  child: Center(
                    child: EnjoyPressable(
                      key: const ValueKey('transcript-jump-current-chip'),
                      onTap: () {
                        _autoScroll.resumeAutoFollow();
                        _autoScroll.scheduleScrollIntoView(force: true);
                      },
                      borderRadius: BorderRadius.circular(t.radiusFull),
                      pressedScale: 0.96,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: ShapeDecoration(
                          color: t.raised,
                          shape: StadiumBorder(side: BorderSide(color: t.line)),
                          shadows: t.shadowFloat,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              EnjoyIcons.target,
                              size: 14,
                              color: t.originalInk,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              l10n?.transcriptJumpToCurrentLine ??
                                  'Jump to current line',
                              style: Theme.of(context).textTheme.labelMedium
                                  ?.copyWith(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: t.ink,
                                  ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

int? _findTranscriptVirtualItemIndex(
  Key key,
  List<TranscriptVirtualItem> items,
  EchoState echo,
) {
  if (key is! ValueKey<String>) return null;
  final raw = key.value;
  if (raw.startsWith('line-')) {
    final lineIndex = int.tryParse(raw.substring(5));
    if (lineIndex == null || lineIndex < 0) return null;
    final int candidate;
    if (!echo.active || echo.startLineIndex < 0) {
      candidate = lineIndex;
    } else if (lineIndex < echo.startLineIndex) {
      candidate = lineIndex;
    } else if (lineIndex <= echo.endLineIndex) {
      return null;
    } else {
      candidate = lineIndex - (echo.endLineIndex - echo.startLineIndex);
    }
    if (candidate >= 0 && candidate < items.length) {
      final item = items[candidate];
      if (item is TranscriptVirtualLine && item.lineIndex == lineIndex) {
        return candidate;
      }
    }
    return null;
  }
  if (raw.startsWith('hl-')) {
    final groupIndex = int.tryParse(raw.substring(3));
    if (groupIndex == null || groupIndex < 0) return null;
    if (groupIndex < items.length) {
      final item = items[groupIndex];
      if (item is TranscriptVirtualHighlightGroup &&
          item.groupIndex == groupIndex) {
        return groupIndex;
      }
    }
    return null;
  }
  if (raw.startsWith('echo-')) {
    if (!echo.active || echo.startLineIndex < 0) return null;
    if (raw != 'echo-${echo.startLineIndex}-${echo.endLineIndex}') {
      return null;
    }
    for (var i = 0; i < items.length; i++) {
      if (items[i] is TranscriptVirtualEcho) return i;
    }
    return null;
  }
  return null;
}
