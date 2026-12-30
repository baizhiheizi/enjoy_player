/// Owned-media alignment: turns a local audio file and cue lines into
/// timeline-attached lines.
///
/// A short clip is aligned in one whole-file pass; a long one is grouped into
/// macro-chunks (up to 4 minutes of contiguous cues separated by <= 30 s gaps)
/// so an hour-long lesson spawns ~15 FFmpeg decodes instead of ~1,000. Both
/// strategies return the attached lines or a typed rejection reason —
/// persisting the result is the caller's job.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:forced_alignment/forced_alignment.dart';

import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/data/subtitle/align_lines_to_pcm.dart';
import 'package:enjoy_player/data/subtitle/attach_alignment_to_lines.dart';
import 'package:enjoy_player/data/subtitle/transcript_line.dart';
import 'package:enjoy_player/features/transcript/application/transcript_enrichment_state.dart';
import 'package:enjoy_player/features/transcript/domain/enrichment_backend.dart';

/// Maximum span of one FFmpeg decode macro-chunk for long-media alignment.
const double kMacroChunkMaxDurationSeconds = 240.0;

/// Maximum silence gap absorbed into the same macro-chunk before starting a new
/// decode window (avoids decoding long dead-air stretches).
const double kMacroChunkMaxGapSeconds = 30.0;

typedef _IndexedLine = ({int index, TranscriptLine line});
typedef _MacroChunk = ({
  double startSeconds,
  double endSeconds,
  List<_IndexedLine> entries,
});

/// Aligns owned media against [lines] and attaches the resulting word /
/// phone spans back onto them.
///
/// Clips up to `kMaxWholeClipSeconds` run the whole-file pipeline; longer ones
/// run the macro-chunked windowed strategy. [onProgress] reports cue-level
/// progress, and [cancel] stops the run before any span is attached.
Future<EnrichAttachment> alignOwnedMedia({
  required EnrichmentBackend backend,
  required List<TranscriptLine> lines,
  required String language,
  required String localPath,
  AlignmentCancelToken? cancel,
  EnrichProgressFn? onProgress,
}) async {
  final lastEnd = lines
      .map((l) => l.endSeconds)
      .fold<double>(0, (a, b) => a > b ? a : b);
  if (lastEnd <= kMaxWholeClipSeconds) {
    return _alignWholeFile(
      backend: backend,
      lines: lines,
      language: language,
      localPath: localPath,
      cancel: cancel,
      onProgress: onProgress,
    );
  }
  return _alignMacroChunks(
    backend: backend,
    lines: lines,
    language: language,
    localPath: localPath,
    cancel: cancel,
    onProgress: onProgress,
  );
}

Future<EnrichAttachment> _alignWholeFile({
  required EnrichmentBackend backend,
  required List<TranscriptLine> lines,
  required String language,
  required String localPath,
  AlignmentCancelToken? cancel,
  EnrichProgressFn? onProgress,
}) async {
  onProgress?.call(completed: 0, total: lines.length);

  final outcome = await alignLinesToPcm(
    decodePcm: () => backend.decodeFile(localPath, cancel: cancel),
    language: language,
    lines: lines,
    align: ({required sourcePcm16k, required language, required segments}) =>
        backend.alignSegments(
          sourcePcm16k: sourcePcm16k,
          language: language,
          segments: segments,
          cancel: cancel,
        ),
    log: logNamed('transcript.enrichment'),
    cancel: cancel,
  );

  switch (outcome) {
    case AlignLinesAttached(lines: final attached):
      onProgress?.call(completed: lines.length, total: lines.length);
      return EnrichAttached(attached);
    case AlignLinesRejected(:final reason):
      return EnrichRejected(reason);
    case AlignLinesUnavailable():
      return const EnrichRejected('audioUnavailable');
    case AlignLinesErrored():
      return const EnrichRejected('internal');
    case AlignLinesCancelled():
      return const EnrichRejected('cancelled');
    case AlignLinesLineCountChanged():
      return const EnrichRejected('line count changed');
  }
}

List<_MacroChunk> _buildMacroChunks(List<_IndexedLine> sortedEntries) {
  final chunks = <_MacroChunk>[];
  if (sortedEntries.isEmpty) return chunks;

  var start = math.max(
    0.0,
    sortedEntries.first.line.startSeconds - kCuePadSeconds,
  );
  var end =
      math.max(
        sortedEntries.first.line.startSeconds,
        sortedEntries.first.line.endSeconds,
      ) +
      kCuePadSeconds;
  var current = <_IndexedLine>[sortedEntries.first];

  for (var i = 1; i < sortedEntries.length; i++) {
    final entry = sortedEntries[i];
    final entryEnd =
        math.max(entry.line.startSeconds, entry.line.endSeconds) +
        kCuePadSeconds;
    final candidateEnd = math.max(end, entryEnd);
    final gap = entry.line.startSeconds - end;
    if (gap <= kMacroChunkMaxGapSeconds &&
        (candidateEnd - start) <= kMacroChunkMaxDurationSeconds) {
      current.add(entry);
      end = candidateEnd;
    } else {
      chunks.add((startSeconds: start, endSeconds: end, entries: current));
      start = math.max(0.0, entry.line.startSeconds - kCuePadSeconds);
      end = entryEnd;
      current = <_IndexedLine>[entry];
    }
  }
  chunks.add((startSeconds: start, endSeconds: end, entries: current));
  return chunks;
}

Future<EnrichAttachment> _alignMacroChunks({
  required EnrichmentBackend backend,
  required List<TranscriptLine> lines,
  required String language,
  required String localPath,
  AlignmentCancelToken? cancel,
  EnrichProgressFn? onProgress,
}) async {
  onProgress?.call(completed: 0, total: lines.length);
  final indexed = <_IndexedLine>[];
  var blankCount = 0;
  for (var i = 0; i < lines.length; i++) {
    if (lines[i].text.trim().isEmpty) {
      blankCount++;
      continue;
    }
    indexed.add((index: i, line: lines[i]));
  }
  indexed.sort((a, b) {
    final startCmp = a.line.startSeconds.compareTo(b.line.startSeconds);
    if (startCmp != 0) return startCmp;
    return a.line.endSeconds.compareTo(b.line.endSeconds);
  });

  final chunks = _buildMacroChunks(indexed);
  final segments = <TimelineEntry>[];
  var completed = blankCount;

  for (final chunk in chunks) {
    if (cancel?.isCancelled ?? false) {
      return const EnrichRejected('cancelled');
    }
    try {
      final rawDuration = chunk.endSeconds - chunk.startSeconds;
      final duration = rawDuration <= 0 ? kMinAudioSeconds : rawDuration;
      late final Float32List pcm;
      try {
        pcm = await backend.decodeWindow(
          pathOrUri: localPath,
          startSeconds: chunk.startSeconds,
          durationSeconds: duration,
          cancel: cancel,
        );
      } on Object catch (e, st) {
        if (cancel?.isCancelled ?? false) {
          return const EnrichRejected('cancelled');
        }
        logNamed('transcript.enrichment').warning(
          'macro-chunk extract failed at ${chunk.startSeconds.toStringAsFixed(2)}s: $e',
          e,
          st,
        );
        continue;
      }
      if (cancel?.isCancelled ?? false) {
        return const EnrichRejected('cancelled');
      }
      if (pcm.isEmpty) continue;

      if (chunk.entries.length == 1) {
        final cancelled = await _alignSingleCueChunk(
          backend: backend,
          pcm: pcm,
          entry: chunk.entries.single,
          chunkStart: chunk.startSeconds,
          language: language,
          cancel: cancel,
          outSegments: segments,
        );
        if (cancelled) return const EnrichRejected('cancelled');
      } else {
        final cancelled = await _alignMultiCueChunk(
          backend: backend,
          pcm: pcm,
          chunk: chunk,
          language: language,
          cancel: cancel,
          outSegments: segments,
        );
        if (cancelled) return const EnrichRejected('cancelled');
      }
    } finally {
      completed += chunk.entries.length;
      onProgress?.call(completed: completed, total: lines.length);
    }
  }

  if (cancel?.isCancelled ?? false) {
    return const EnrichRejected('cancelled');
  }
  if (segments.isEmpty) {
    return const EnrichRejected('internal');
  }
  segments.sort((a, b) => ((a.id as int?) ?? 0).compareTo((b.id as int?) ?? 0));
  final attached = attachAlignmentToLines(
    lines,
    AlignmentResult(
      timeline: segments,
      wordTimeline: const [],
      transcript: lines.map((l) => l.text).join(' '),
      language: language,
      durationSeconds: lines.last.endSeconds,
    ),
  );
  return EnrichAttached(attached);
}

Future<bool> _alignSingleCueChunk({
  required EnrichmentBackend backend,
  required Float32List pcm,
  required _IndexedLine entry,
  required double chunkStart,
  required String language,
  required AlignmentCancelToken? cancel,
  required List<TimelineEntry> outSegments,
}) async {
  late final AlignmentOutcome outcome;
  try {
    outcome = await backend.align(
      sourcePcm16k: pcm,
      transcript: entry.line.text,
      language: language,
      cancel: cancel,
      timeOffset: chunkStart,
    );
  } on Object catch (e, st) {
    if (cancel?.isCancelled ?? false) return true;
    logNamed(
      'transcript.enrichment',
    ).warning('align threw for cue ${entry.index}: $e', e, st);
    return false;
  }
  switch (outcome) {
    case AlignmentFailed(:final failure):
      return failure.reason == AlignmentFailureReason.cancelled ||
          (cancel?.isCancelled ?? false);
    case AlignmentSuccess(:final result):
      final tagged = result.timeline.where(
        (e) => e.type == TimelineEntryType.segment,
      );
      if (tagged.isEmpty) {
        outSegments.add(
          TimelineEntry(
            type: TimelineEntryType.segment,
            text: entry.line.text,
            startTime: entry.line.startSeconds,
            endTime: entry.line.endSeconds,
            id: entry.index,
            timeline: result.wordTimeline,
          ),
        );
      } else {
        outSegments.add(tagged.first.copyWithId(entry.index));
      }
      return false;
  }
}

Future<bool> _alignMultiCueChunk({
  required EnrichmentBackend backend,
  required Float32List pcm,
  required _MacroChunk chunk,
  required String language,
  required AlignmentCancelToken? cancel,
  required List<TimelineEntry> outSegments,
}) async {
  final chunkStart = chunk.startSeconds;
  final relSegments = [
    for (final entry in chunk.entries)
      () {
        final relStart = math.max(0.0, entry.line.startSeconds - chunkStart);
        final relEnd = math.max(relStart, entry.line.endSeconds - chunkStart);
        return AlignmentSegment(
          text: entry.line.text,
          startTime: relStart,
          endTime: relEnd,
          id: entry.index,
        );
      }(),
  ];
  late final AlignmentOutcome outcome;
  try {
    outcome = await backend.alignSegments(
      sourcePcm16k: pcm,
      language: language,
      segments: relSegments,
      cancel: cancel,
    );
  } on Object catch (e, st) {
    if (cancel?.isCancelled ?? false) return true;
    logNamed(
      'transcript.enrichment',
    ).warning('alignSegments threw for macro-chunk at $chunkStart: $e', e, st);
    return false;
  }
  switch (outcome) {
    case AlignmentFailed(:final failure):
      return failure.reason == AlignmentFailureReason.cancelled ||
          (cancel?.isCancelled ?? false);
    case AlignmentSuccess(:final result):
      // Shift chunk-relative engine timestamps back onto media-global time.
      for (final entry in result.timeline) {
        if (entry.type != TimelineEntryType.segment) continue;
        outSegments.add(_shiftEntry(entry, chunkStart));
      }
      return false;
  }
}

TimelineEntry _shiftEntry(TimelineEntry entry, double offsetSeconds) {
  if (offsetSeconds == 0.0) return entry;
  return TimelineEntry(
    type: entry.type,
    text: entry.text,
    startTime: entry.startTime + offsetSeconds,
    endTime: entry.endTime + offsetSeconds,
    confidence: entry.confidence,
    id: entry.id,
    timeline: entry.timeline
        ?.map((child) => _shiftEntry(child, offsetSeconds))
        .toList(),
  );
}

extension on TimelineEntry {
  TimelineEntry copyWithId(int id) {
    return TimelineEntry(
      type: type,
      text: text,
      startTime: startTime,
      endTime: endTime,
      timeline: timeline,
      confidence: confidence,
      id: id,
    );
  }
}
