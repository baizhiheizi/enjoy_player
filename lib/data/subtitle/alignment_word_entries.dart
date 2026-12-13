/// Shared word collection over forced-alignment timelines.
library;

import 'package:forced_alignment/forced_alignment.dart';

/// Word entries under [root] in tree order.
///
/// A word node is included iff its trimmed text is non-empty; word nodes are
/// never descended into. Non-word nodes are descended into when they carry a
/// child timeline.
List<TimelineEntry> collectAlignmentWords(TimelineEntry root) {
  final out = <TimelineEntry>[];
  void walk(TimelineEntry entry) {
    if (entry.type == TimelineEntryType.word) {
      if (entry.text.trim().isNotEmpty) {
        out.add(entry);
      }
      return;
    }
    final children = entry.timeline;
    if (children == null) return;
    for (final child in children) {
      walk(child);
    }
  }

  walk(root);
  return out;
}

/// Word entries for [result]: tree words first, else the filtered
/// [AlignmentResult.wordTimeline] fallback.
///
/// Fallback entries are kept iff they are word entries with non-empty trimmed
/// text; empty-text and non-word entries are dropped.
List<TimelineEntry> alignmentWordEntries(AlignmentResult result) {
  final fromTree = [
    for (final entry in result.timeline) ...collectAlignmentWords(entry),
  ];
  if (fromTree.isNotEmpty) return fromTree;
  return [
    for (final entry in result.wordTimeline)
      if (entry.type == TimelineEntryType.word && entry.text.trim().isNotEmpty)
        entry,
  ];
}

/// Phone entries directly under [word] with non-empty trimmed text.
List<TimelineEntry> phoneEntriesOf(TimelineEntry word) {
  final children = word.timeline;
  if (children == null || children.isEmpty) return const [];
  return [
    for (final child in children)
      if (child.type == TimelineEntryType.phone && child.text.trim().isNotEmpty)
        child,
  ];
}
