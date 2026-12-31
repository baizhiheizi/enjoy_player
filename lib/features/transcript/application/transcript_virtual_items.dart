/// Flat render-item model for the scrollable transcript list: the echoed line
/// range collapses into one card slot, every other line stays its own row, and
/// active highlight filtering projects only contiguous highlight groups.
library;

import 'package:enjoy_player/core/echo/echo_state.dart';
import 'package:enjoy_player/data/api/services/ai/media_highlights_api.dart';
import 'package:enjoy_player/domain/transcript_line.dart';

sealed class TranscriptVirtualItem {
  const TranscriptVirtualItem();
}

class TranscriptVirtualEcho extends TranscriptVirtualItem {
  const TranscriptVirtualEcho(this.startLineIndex, this.endLineIndex);

  final int startLineIndex;
  final int endLineIndex;
}

class TranscriptVirtualLine extends TranscriptVirtualItem {
  const TranscriptVirtualLine(this.lineIndex);

  final int lineIndex;
}

class TranscriptVirtualHighlightGroup extends TranscriptVirtualItem {
  const TranscriptVirtualHighlightGroup({
    required this.groupIndex,
    required this.segment,
  });

  final int groupIndex;
  final MediaHighlightSegment segment;
}

List<TranscriptVirtualItem> buildTranscriptVirtualItems(
  List<TranscriptLine> lines,
  EchoState echo, {
  List<MediaHighlightSegment> highlightSegments = const [],
  bool highlightFilterEnabled = false,
  int activeGroupIndex = 0,
}) {
  if (highlightFilterEnabled && highlightSegments.isNotEmpty) {
    final out = <TranscriptVirtualItem>[];
    for (var i = 0; i < highlightSegments.length; i++) {
      final seg = highlightSegments[i];
      if (seg.startCueIndex < 0 || seg.endCueIndex >= lines.length) continue;
      if (echo.active && i == activeGroupIndex) {
        out.add(TranscriptVirtualEcho(seg.startCueIndex, seg.endCueIndex));
      } else {
        out.add(TranscriptVirtualHighlightGroup(groupIndex: i, segment: seg));
      }
    }
    return out;
  }
  final out = <TranscriptVirtualItem>[];
  var i = 0;
  while (i < lines.length) {
    if (echo.active && i == echo.startLineIndex) {
      out.add(TranscriptVirtualEcho(echo.startLineIndex, echo.endLineIndex));
      i = echo.endLineIndex + 1;
      continue;
    }
    out.add(TranscriptVirtualLine(i));
    i++;
  }
  return out;
}
