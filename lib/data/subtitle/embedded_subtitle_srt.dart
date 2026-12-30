part of 'embedded_subtitle_service.dart';

typedef _ParsedSrtPayload = ({
  bool isEmpty,
  String timelineJson,
  String? emptyPreview,
});

_ParsedSrtPayload _parseCleanAndEncodeSrtSync(
  ({String srtText, bool includeEmptyPreview}) arg,
) {
  final cleaned = SubtitleParserFacade.stripAssTags(arg.srtText);
  final lines = const SubtitleParserFacade().parseWithHint(
    cleaned,
    fileName: 'track.srt',
  );
  if (lines.isEmpty) {
    final preview = !arg.includeEmptyPreview
        ? null
        : (cleaned.length > 500 ? cleaned.substring(0, 500) : cleaned);
    return (isEmpty: true, timelineJson: '', emptyPreview: preview);
  }
  return (
    isEmpty: false,
    timelineJson: encodeTimelineJson(lines),
    emptyPreview: null,
  );
}

Future<List<_ParsedSrtPayload>> _parseCleanAndEncodeBatch(
  List<String> srtTexts, {
  bool includeEmptyPreview = false,
}) async {
  if (srtTexts.isEmpty) return const [];
  if (srtTexts.length == 1) {
    return [
      await _parseCleanAndEncodeSrtGated(
        srtTexts.first,
        includeEmptyPreview: includeEmptyPreview,
      ),
    ];
  }
  const maxConcurrency = 4;
  final out = List<_ParsedSrtPayload?>.filled(srtTexts.length, null);
  var next = 0;

  Future<void> worker() async {
    while (next < srtTexts.length) {
      final index = next++;
      out[index] = await _parseCleanAndEncodeSrtGated(
        srtTexts[index],
        includeEmptyPreview: includeEmptyPreview,
      );
    }
  }

  final workerCount = srtTexts.length < maxConcurrency
      ? srtTexts.length
      : maxConcurrency;
  await Future.wait([for (var i = 0; i < workerCount; i++) worker()]);
  return [for (final item in out) item!];
}

Future<_ParsedSrtPayload> _parseCleanAndEncodeSrtGated(
  String srtText, {
  bool includeEmptyPreview = false,
}) async {
  if (srtText.length > kParseSubtitleComputeBytes) {
    return Isolate.run(
      () => _parseCleanAndEncodeSrtSync((
        srtText: srtText,
        includeEmptyPreview: includeEmptyPreview,
      )),
      debugName: 'embedded-subtitle-parse-encode',
    );
  }
  final cleaned = SubtitleParserFacade.stripAssTags(srtText);
  final lines = await const SubtitleParserFacade().parseWithHintGated(
    cleaned,
    fileName: 'track.srt',
  );
  if (lines.isEmpty) {
    final preview = !includeEmptyPreview
        ? null
        : (cleaned.length > 500 ? cleaned.substring(0, 500) : cleaned);
    return (isEmpty: true, timelineJson: '', emptyPreview: preview);
  }
  final timelineJson = await encodeTimelineJsonGated(lines);
  return (isEmpty: false, timelineJson: timelineJson, emptyPreview: null);
}

TranscriptRow _rowFromEncodedSubtitle({
  required String targetId,
  required String targetTypeDexie,
  required String language,
  required String label,
  required int trackIndex,
  required String timelineJson,
}) {
  final now = DateTime.now();
  const source = 'user';
  final id = enjoyTranscriptId(
    targetType: targetTypeDexie,
    targetId: targetId,
    language: language,
    source: source,
  );
  return buildTranscriptRow(
    id: id,
    targetType: targetTypeDexie,
    targetId: targetId,
    language: language,
    source: source,
    timelineJson: timelineJson,
    referenceId: 'embedded:$trackIndex',
    label: label,
    trackIndex: trackIndex,
    createdAt: now,
  );
}
