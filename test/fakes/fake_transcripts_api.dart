import 'dart:async';

import 'package:enjoy_player/data/api/services/ai/youtube_transcripts_api.dart';

typedef RecordedTranscriptUpload = ({
  String videoId,
  String language,
  String source,
  List<Map<String, dynamic>> timeline,
});

/// Recording [YoutubeTranscriptsClient] with configurable cache hits, listed
/// tracks, failure toggle, and async hooks for blocking/retry tests.
class FakeTranscriptsApi implements YoutubeTranscriptsClient {
  FakeTranscriptsApi({
    Map<String, Map<String, dynamic>>? cacheHits,
    Map<String, List<Map<String, dynamic>>>? listedTracks,
    this.uploadShouldFail = false,
    this.onUpload,
    this.onGetCached,
  }) : cacheHits = cacheHits ?? <String, Map<String, dynamic>>{},
       listedTracks = listedTracks ?? <String, List<Map<String, dynamic>>>{};

  final Map<String, Map<String, dynamic>> cacheHits;
  final Map<String, List<Map<String, dynamic>>> listedTracks;
  bool uploadShouldFail;
  final Future<bool> Function()? onUpload;
  final Future<void> Function(String videoId, String language)? onGetCached;

  final List<({String videoId, String language})> getCalls =
      <({String videoId, String language})>[];
  final List<String> listCalls = <String>[];
  final List<RecordedTranscriptUpload> uploads = <RecordedTranscriptUpload>[];

  /// Completes when the first `uploadTranscript` call records into [uploads].
  final Completer<void> firstUpload = Completer<void>();

  @override
  Future<Map<String, dynamic>?> getCachedTranscript({
    required String videoId,
    required String language,
  }) async {
    getCalls.add((videoId: videoId, language: language));
    if (onGetCached != null) {
      await onGetCached!(videoId, language);
    }
    return cacheHits['$videoId|$language'] ?? cacheHits['$videoId/$language'];
  }

  @override
  Future<List<Map<String, dynamic>>> listCachedTranscripts({
    required String videoId,
  }) async {
    listCalls.add(videoId);
    final explicit = listedTracks[videoId];
    if (explicit != null) return explicit;
    return [
      for (final entry in cacheHits.entries)
        if (entry.key.startsWith('$videoId/')) entry.value,
    ];
  }

  @override
  Future<bool> uploadTranscript({
    required String videoId,
    required String language,
    required String source,
    required List<Map<String, dynamic>> timeline,
    Map<String, dynamic>? metadata,
  }) async {
    uploads.add((
      videoId: videoId,
      language: language,
      source: source,
      timeline: [
        for (final entry in timeline) Map<String, dynamic>.from(entry),
      ],
    ));
    if (!firstUpload.isCompleted) {
      firstUpload.complete();
    }
    if (onUpload != null) {
      return onUpload!();
    }
    return !uploadShouldFail;
  }

  @override
  Future<List<Map<String, dynamic>>> fetchClientProfiles() async =>
      const <Map<String, dynamic>>[];
}
