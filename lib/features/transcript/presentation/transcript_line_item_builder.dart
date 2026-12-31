/// Per-row rendering for the scrollable transcript list: turns one
/// [TranscriptVirtualItem] into exactly one list row.
library;

import 'dart:async' show unawaited;

import 'package:enjoy_player/core/transcript/transcript_density.dart';
import 'package:enjoy_player/domain/transcript_line.dart';
import 'package:enjoy_player/features/player/application/echo_mode_provider.dart';
import 'package:enjoy_player/features/player/application/player_interactions.dart';
import 'package:enjoy_player/features/transcript/application/echo_region_bounds.dart';
import 'package:enjoy_player/features/transcript/application/media_highlights_controller.dart';
import 'package:enjoy_player/features/transcript/application/transcript_line_alignment.dart';
import 'package:enjoy_player/features/transcript/application/transcript_playback_highlight_provider.dart';
import 'package:enjoy_player/features/transcript/application/transcript_virtual_items.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_auto_scroll_controller.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_echo_loop_edge_row.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_echo_region_merged_card.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_highlight_group_card.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_line_pipeline.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Values the per-row builder reads that are stable for one list build, so the
/// [ListView.builder] closure allocates one scope per build instead of
/// capturing the watch results per row.
final class TranscriptListItemScope {
  const TranscriptListItemScope({
    required this.ref,
    required this.scroll,
    required this.mediaId,
    required this.lines,
    required this.echo,
    required this.hasActiveCue,
    required this.readyCueZero,
    required this.recordingTake,
    required this.blurPractice,
    required this.highlightFilterActive,
    required this.highlightGroupCount,
    required this.activeHighlightGroupIndex,
    required this.highlightNoteExpanded,
    required this.highlightedCueIndexes,
    required this.secondaryLines,
    required this.secondaryMatcher,
    required this.tiles,
    required this.lineRecordingCounts,
    required this.density,
  });

  final WidgetRef ref;
  final TranscriptAutoScrollController scroll;
  final String mediaId;
  final List<TranscriptLine> lines;
  final EchoState echo;
  final bool hasActiveCue;
  final bool readyCueZero;
  final bool recordingTake;
  final bool blurPractice;
  final bool highlightFilterActive;
  final int highlightGroupCount;
  final int activeHighlightGroupIndex;
  final bool highlightNoteExpanded;
  final Set<int> highlightedCueIndexes;
  final List<TranscriptLine> secondaryLines;
  final TranscriptSecondaryMatcher secondaryMatcher;
  final TranscriptLineTileScope tiles;
  final Map<int, int>? lineRecordingCounts;
  final TranscriptDensity density;
}

Widget buildTranscriptListItem(
  BuildContext context,
  TranscriptListItemScope scope,
  TranscriptVirtualItem item,
) {
  switch (item) {
    case final TranscriptVirtualEcho e:
      return _TranscriptEchoListSlot(
        key: ValueKey<String>('echo-${e.startLineIndex}-${e.endLineIndex}'),
        scope: scope,
      );
    case final TranscriptVirtualHighlightGroup g:
      return _TranscriptHighlightGroupListSlot(
        key: ValueKey<String>('hl-${g.groupIndex}'),
        scope: scope,
        group: g,
      );
    case final TranscriptVirtualLine vl:
      final lineIndex = vl.lineIndex;
      final line = scope.lines[lineIndex];
      final loopEdge =
          !scope.echo.active ||
              scope.recordingTake ||
              scope.highlightFilterActive
          ? null
          : lineIndex == scope.echo.startLineIndex - 1
          ? EchoLoopEdge.above
          : lineIndex == scope.echo.endLineIndex + 1
          ? EchoLoopEdge.below
          : null;
      if (loopEdge == EchoLoopEdge.below) {
        return SizedBox.shrink(key: ValueKey<String>('line-$lineIndex'));
      }
      if (loopEdge != null) {
        return Padding(
          key: ValueKey<String>('line-$lineIndex'),
          padding: EdgeInsets.only(bottom: scope.density.lineInterGap),
          child: EchoLoopEdgeRow(
            line: line,
            edge: loopEdge,
            canDrop: scope.echo.endLineIndex > scope.echo.startLineIndex,
          ),
        );
      }

      return _TranscriptLineListSlot(
        key: ValueKey<String>('line-$lineIndex'),
        scope: scope,
        lineIndex: lineIndex,
      );
  }
}

class _TranscriptHighlightGroupListSlot extends ConsumerWidget {
  const _TranscriptHighlightGroupListSlot({
    required this.scope,
    required this.group,
    super.key,
  });

  final TranscriptListItemScope scope;
  final TranscriptVirtualHighlightGroup group;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final seg = group.segment;
    final activeCueIndex = ref.watch(
      activeCueIndexProvider(scope.mediaId)
          .select((cueIndex) => seg.containsCue(cueIndex) ? cueIndex : -1),
    );
    final isActiveGroup = group.groupIndex == scope.activeHighlightGroupIndex;
    Widget card = TranscriptHighlightGroupCard(
      tiles: scope.tiles,
      segment: seg,
      groupIndex: group.groupIndex,
      groupCount: scope.highlightGroupCount,
      isActiveGroup: isActiveGroup,
      activeCueIndex: activeCueIndex,
      noteExpanded: isActiveGroup && scope.highlightNoteExpanded,
      dimWhenInactive: scope.hasActiveCue,
      lineRecordingCounts: scope.lineRecordingCounts,
      useYouAccent: scope.blurPractice,
      onSelectGroup: () => unawaited(
        ref
            .read(playerInteractionsProvider)
            .seekToHighlightGroup(group.groupIndex),
      ),
      onToggleNote: () => ref
          .read(mediaHighlightsCtrlProvider(scope.mediaId).notifier)
          .toggleNoteExpanded(),
    );
    if (isActiveGroup) {
      card = KeyedSubtree(
        key: scope.scroll.scrollKeyForActiveLine(seg.startCueIndex),
        child: card,
      );
    }
    return Padding(
      padding: EdgeInsets.only(bottom: scope.density.lineInterGap),
      child: card,
    );
  }
}

class _TranscriptEchoListSlot extends ConsumerWidget {
  const _TranscriptEchoListSlot({required this.scope, super.key});

  final TranscriptListItemScope scope;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final echo =
        activeEchoForTranscript(
          ref.watch(echoModeProvider),
          scope.lines.length,
        ) ??
        scope.echo;
    final activeCueIndex = ref.watch(
      activeCueIndexProvider(scope.mediaId).select(
        (cueIndex) =>
            (cueIndex >= echo.startLineIndex && cueIndex <= echo.endLineIndex)
            ? cueIndex
            : -1,
      ),
    );
    return Padding(
      padding: EdgeInsets.only(bottom: scope.density.lineInterGap),
      child: KeyedSubtree(
        key: scope.scroll.scrollKeyForEcho(echo),
        child: EchoRegionMergedCard(
          mediaId: scope.mediaId,
          lines: scope.lines,
          echo: echo,
          activeCueIndex: activeCueIndex,
          secondaryLines: scope.secondaryLines,
          secondaryMatcher: scope.secondaryMatcher,
        ),
      ),
    );
  }
}

class _TranscriptLineListSlot extends ConsumerWidget {
  const _TranscriptLineListSlot({
    required this.scope,
    required this.lineIndex,
    super.key,
  });

  final TranscriptListItemScope scope;
  final int lineIndex;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isCueActive = ref.watch(
      activeCueIndexProvider(scope.mediaId)
          .select((cueIndex) => cueIndex == lineIndex),
    );
    final isActive = isCueActive || (scope.readyCueZero && lineIndex == 0);
    final inEcho =
        scope.echo.active &&
        lineIndex >= scope.echo.startLineIndex &&
        lineIndex <= scope.echo.endLineIndex;
    final lensDistance = !scope.echo.active || inEcho
        ? 0
        : (lineIndex < scope.echo.startLineIndex
                  ? scope.echo.startLineIndex - lineIndex
                  : lineIndex - scope.echo.endLineIndex)
              .clamp(1, 3);
    final built = buildTranscriptLineTile(
      scope: scope.tiles,
      context: context,
      lineIndex: lineIndex,
      isActive: isActive,
      inEcho: inEcho,
      groupedInEcho: false,
      selectable: isActive,
      dimWhenInactive: scope.hasActiveCue,
      lookupEnabled: isActive,
      retranslateEnabled: isActive || inEcho,
      lensDistance: lensDistance,
      isHighlighted: scope.highlightedCueIndexes.contains(lineIndex),
      recordingCount: scope.lineRecordingCounts?[lineIndex],
    );

    Widget tile = built.tile;
    if (isActive) {
      tile = KeyedSubtree(
        key: scope.scroll.scrollKeyForActiveLine(lineIndex),
        child: tile,
      );
    }

    return Padding(
      padding: EdgeInsets.only(bottom: scope.density.lineInterGap),
      child: tile,
    );
  }
}
