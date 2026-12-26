part of 'transcript_repository.dart';

/// Module-private helpers shared by the [TranscriptRepository] part files:
/// track-summary mapping, source normalization / ordering, and robust server
/// date parsing. (Timeline decoding, cache keying, and the preload threshold
/// live in `lib/data/subtitle/transcript_timeline_codec.dart` — issue #766.)

TranscriptTrack _trackFromSummary(TranscriptTrackSummary summary) {
  return TranscriptTrack(
    id: summary.id,
    targetType: summary.targetType,
    targetId: summary.targetId,
    language: summary.language,
    source: summary.source,
    label: summary.label,
    trackIndex: summary.trackIndex,
  );
}

TranscriptTimelineRevision _revisionOf(TranscriptRow row) => (
  updatedAt: row.updatedAt,
  jsonLength: timelineJsonCharacterCount(row.timelineJson),
);

String _normalizeSource(String raw) {
  switch (raw) {
    case 'official':
    case 'auto':
    case 'ai':
    case 'user':
      return raw;
    default:
      return 'official';
  }
}

DateTime _parseServerDate(dynamic v, DateTime fallback) {
  if (v is String) {
    return DateTime.tryParse(v) ?? fallback;
  }
  return fallback;
}

final Logger _log = logNamed('TranscriptRepository');
