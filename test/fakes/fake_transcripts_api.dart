import 'package:enjoy_player/data/api/services/ai/youtube_transcripts_api.dart';

typedef RecordedTranscriptUpload = ({
  String videoId,
  String language,
  String source,
  List<Map<String, dynamic>> timeline,
});

/// Recording [YoutubeTranscriptsClient] with optional failure toggle or async
/// upload hook for blocking/retry tests.
class FakeTranscriptsApi implements YoutubeTranscriptsClient {
  FakeTranscriptsApi({this.uploadShouldFail = false, this.onUpload});

  bool uploadShouldFail;
  final Future<bool> Function()? onUpload;
  final List<RecordedTranscriptUpload> uploads = <RecordedTranscriptUpload>[];

  @override
  Future<Map<String, dynamic>?> getCachedTranscript({
    required String videoId,
    required String language,
  }) async => null;

  @override
  Future<List<Map<String, dynamic>>> listCachedTranscripts({
    required String videoId,
  }) async => const <Map<String, dynamic>>[];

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
    if (onUpload != null) {
      return onUpload!();
    }
    return !uploadShouldFail;
  }

  @override
  Future<List<Map<String, dynamic>>> fetchClientProfiles() async =>
      const <Map<String, dynamic>>[];
}
