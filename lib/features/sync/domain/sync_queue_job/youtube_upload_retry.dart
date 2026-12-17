part of '../sync_queue_job.dart';

final RegExp _kYoutubeUploadKindProbe = RegExp(
  r'"kind"\s*:\s*"youtube_upload"',
);

Future<SyncYoutubeUploadRetry?> _decodeYoutubeUploadRetry(
  String? payloadJson,
) async {
  if (payloadJson == null || !_kYoutubeUploadKindProbe.hasMatch(payloadJson)) {
    return null;
  }
  final Object? decoded;
  try {
    decoded = await decodeJsonGated(payloadJson);
  } on Object {
    return null;
  }
  final payload = castJsonObjectOrNull(decoded);
  if (payload == null || payload['kind'] != 'youtube_upload') {
    return null;
  }

  final videoId = payload['videoId'];
  final language = payload['language'];
  final source = payload['source'];
  final rawTimeline = payload['timeline'];
  List<Map<String, dynamic>>? timeline;
  if (rawTimeline is List) {
    final parsed = <Map<String, dynamic>>[];
    var tainted = false;
    for (final entry in rawTimeline) {
      final cast = castJsonObjectOrNull(entry);
      if (cast == null) {
        tainted = true;
        break;
      }
      parsed.add(cast);
    }
    timeline = tainted ? null : parsed;
  }
  if (videoId is! String ||
      videoId.isEmpty ||
      language is! String ||
      language.isEmpty ||
      source is! String ||
      source.isEmpty ||
      timeline == null ||
      timeline.isEmpty) {
    return null;
  }
  return SyncYoutubeUploadRetry(
    videoId: videoId,
    language: language,
    source: source,
    timeline: timeline,
  );
}

/// Durable YouTube worker transcript-upload retry payload.
final class SyncYoutubeUploadRetry extends SyncQueueJob {
  const SyncYoutubeUploadRetry({
    required this.videoId,
    required this.language,
    required this.source,
    required this.timeline,
  });

  final String videoId;
  final String language;
  final String source;
  final List<Map<String, dynamic>> timeline;

  @override
  SyncQueueJobWire encode() => SyncQueueJobWire(
    entityType: SyncEntityType.video.wireName,
    entityId: '$videoId/$language',
    action: SyncAction.update.wireName,
    payloadJson: jsonEncode(<String, dynamic>{
      'kind': 'youtube_upload',
      'videoId': videoId,
      'language': language,
      'source': source,
      'timeline': timeline,
    }),
  );
}
