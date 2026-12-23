/// Regression tests for the YouTube transcript three-tier fallback chain
/// (`_TranscriptRepositoryYoutubeFetch` / `_TranscriptRepositoryYoutubeWorkerCache`):
/// worker-cache hits, broad language list hits, fallback-served cached tracks
/// after a direct-fetch failure, total-miss error reporting, cache bypass
/// with worker re-upload, unknown-language handling, and video-id fallback
/// from the playback URL.
///
/// All I/O is faked (`YoutubeTranscriptsClient`, `YoutubeCaptionFetcher`,
/// in-memory Drift) so the chain is exercised end to end with zero network.
library;

import 'dart:async';

import 'package:drift/native.dart';
import 'package:enjoy_player/core/analytics/analytics_events.dart';
import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/data/api/api_client.dart';
import 'package:enjoy_player/data/api/services/ai/youtube_transcripts_api.dart';
import 'package:enjoy_player/data/api/services/transcript_api.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/subtitle/transcript_line.dart';
import 'package:enjoy_player/features/transcript/data/transcript_repository.dart';
import 'package:enjoy_player/features/transcript/data/youtube_caption_fetcher.dart';
import 'package:enjoy_player/features/transcript/domain/transcript_fetch_status.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';

const _kVid = 'dQw4w9WgXcQ';

Map<String, dynamic> _cachedBody({
  String language = 'en',
  List<Map<String, dynamic>> timeline = const [
    {'text': 'hello', 'start': 0, 'duration': 1000},
  ],
  String source = 'official',
}) => {'language': language, 'source': source, 'timeline': timeline};

class _RecordingWorkerClient implements YoutubeTranscriptsClient {
  _RecordingWorkerClient({this.cachedTranscript, this.cachedList = const []});

  final Map<String, dynamic>? cachedTranscript;
  final List<Map<String, dynamic>> cachedList;

  final getCachedTranscriptCalls = <({String videoId, String language})>[];
  final listCalls = <String>[];
  final uploads =
      <({String videoId, String language, String source, int lineCount})>[];

  @override
  Future<Map<String, dynamic>?> getCachedTranscript({
    required String videoId,
    required String language,
  }) async {
    getCachedTranscriptCalls.add((videoId: videoId, language: language));
    return cachedTranscript;
  }

  @override
  Future<List<Map<String, dynamic>>> listCachedTranscripts({
    required String videoId,
  }) async {
    listCalls.add(videoId);
    return cachedList;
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
      lineCount: timeline.length,
    ));
    return true;
  }

  @override
  Future<List<Map<String, dynamic>>> fetchClientProfiles() async => const [];
}

class _ThrowingTranscriptApi extends TranscriptApi {
  _ThrowingTranscriptApi({this.error, this.response = const []})
    : super(
        ApiClient(
          getBaseUrl: () async => 'https://example.invalid',
          getAccessToken: () async => null,
          httpClient: MockClient(
            (request) async => throw StateError('HTTP must not be called'),
          ),
        ),
      );

  final Object? error;
  final List<JsonMap> response;

  @override
  Future<List<JsonMap>> transcripts({
    String? targetId,
    String? targetType,
    String? source,
    String? language,
  }) async {
    final err = error;
    if (err != null) throw err;
    return response;
  }
}

class _StubFetcher extends YoutubeCaptionFetcher {
  _StubFetcher(this.result)
    : super(
        httpClient: MockClient(
          (request) async => throw StateError(
            'InnerTube HTTP must not be reached; stub returns directly',
          ),
        ),
      );

  final AllCaptionsResult result;
  final calls = <({String videoId, String preferredLang})>[];

  @override
  Future<AllCaptionsResult> fetchAllSubtitles({
    required String videoId,
    String preferredLang = 'en',
  }) async {
    calls.add((videoId: videoId, preferredLang: preferredLang));
    return result;
  }
}

Future<void> _insertYoutubeVideo(
  AppDatabase db, {
  String id = 'v-yt',
  String vid = _kVid,
  String language = 'en',
  String? mediaUrl,
}) async {
  final now = DateTime.utc(2026, 1, 1);
  await db.videoDao.insertRow(
    VideoRow(
      id: id,
      vid: vid,
      provider: 'youtube',
      title: 'YT',
      description: null,
      thumbnailUrl: null,
      durationSeconds: 60,
      language: language,
      source: 'youtube',
      localUri: null,
      md5: null,
      size: null,
      mediaUrl: mediaUrl ?? 'https://www.youtube.com/watch?v=$vid',
      syncStatus: null,
      serverUpdatedAt: null,
      createdAt: now,
      updatedAt: now,
    ),
  );
}

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(executor: NativeDatabase.memory());
  });

  tearDown(() => db.close());

  Future<TranscriptCloudFetchResult> runFetch({
    bool force = true,
    bool bypassCache = false,
    required YoutubeTranscriptsClient client,
    required YoutubeCaptionFetcher fetcher,
  }) async {
    final repo = TranscriptRepository(
      db,
      youtubeTranscripts: client,
      youtubeFetcher: fetcher,
    );
    return repo.fetchCloudTranscripts(
      'v-yt',
      force: force,
      bypassCache: bypassCache,
    );
  }

  group('YouTube fetch fallback chain', () {
    test(
      'Tier 1 language-scoped cache hit stores the track and skips InnerTube',
      () async {
        await _insertYoutubeVideo(db);
        final client = _RecordingWorkerClient(cachedTranscript: _cachedBody());
        final fetcher = _StubFetcher(
          const AllCaptionsResult(error: 'must not be called'),
        );

        final result = await runFetch(client: client, fetcher: fetcher);

        expect(result.status, TranscriptCloudFetchStatus.success);
        expect(result.storedCount, 1);
        expect(result.isPartialFallback, isFalse);
        expect(client.getCachedTranscriptCalls, [
          (videoId: _kVid, language: 'en'),
        ]);
        expect(client.listCalls, isEmpty);
        expect(fetcher.calls, isEmpty);
        final primary = await TranscriptRepository(
          db,
        ).primaryTranscriptRowForMedia('v-yt');
        expect(primary?.language, 'en');
      },
    );

    test(
      'cached body with an empty timeline falls through to the list GET and broad-subtag match stores it',
      () async {
        await _insertYoutubeVideo(db);
        final client = _RecordingWorkerClient(
          cachedTranscript: _cachedBody(timeline: const []),
          cachedList: [_cachedBody(language: 'en-US')],
        );
        final fetcher = _StubFetcher(
          const AllCaptionsResult(error: 'must not be called'),
        );

        final result = await runFetch(client: client, fetcher: fetcher);

        expect(result.status, TranscriptCloudFetchStatus.success);
        expect(result.storedCount, 1);
        expect(client.getCachedTranscriptCalls, hasLength(1));
        expect(client.listCalls, [_kVid]);
        expect(fetcher.calls, isEmpty);
        final primary = await TranscriptRepository(
          db,
        ).primaryTranscriptRowForMedia('v-yt');
        expect(primary?.language, 'en-US');
      },
    );

    test(
      'unknown video language skips the language-scoped GET and accepts any cached track',
      () async {
        await _insertYoutubeVideo(db, language: 'und');
        final client = _RecordingWorkerClient(
          cachedList: [_cachedBody(language: 'fr')],
        );
        final fetcher = _StubFetcher(
          const AllCaptionsResult(error: 'must not be called'),
        );

        final result = await runFetch(client: client, fetcher: fetcher);

        expect(result.status, TranscriptCloudFetchStatus.success);
        expect(result.storedCount, 1);
        expect(client.getCachedTranscriptCalls, isEmpty);
        expect(client.listCalls, [_kVid]);
        expect(fetcher.calls, isEmpty);
      },
    );

    test(
      'list without a language match is served as partial fallback when the direct fetch fails',
      () async {
        await _insertYoutubeVideo(db);
        final client = _RecordingWorkerClient(
          cachedList: [_cachedBody(language: 'fr')],
        );
        final fetcher = _StubFetcher(
          const AllCaptionsResult(error: 'all profiles failed'),
        );

        final result = await runFetch(client: client, fetcher: fetcher);

        expect(result.status, TranscriptCloudFetchStatus.success);
        expect(result.storedCount, 1);
        expect(result.isPartialFallback, isTrue);
        expect(fetcher.calls, hasLength(1));
        final primary = await TranscriptRepository(
          db,
        ).primaryTranscriptRowForMedia('v-yt');
        expect(primary?.language, 'fr');
      },
    );

    test('empty cache and failing direct fetch report an error', () async {
      await _insertYoutubeVideo(db);
      final client = _RecordingWorkerClient();
      final fetcher = _StubFetcher(
        const AllCaptionsResult(error: 'all profiles failed'),
      );

      final result = await runFetch(client: client, fetcher: fetcher);

      expect(result.status, TranscriptCloudFetchStatus.error);
      expect(result.storedCount, 0);
      expect(result.errorMessage, 'all profiles failed');
      expect(result.failureReason, AnalyticsFailureReason.server);
      expect(result.isPartialFallback, isFalse);
    });

    test('classifies YouTube direct fetch errors onto analytics reasons', () async {
      await _insertYoutubeVideo(db);
      final client = _RecordingWorkerClient();

      final timeoutResult = await runFetch(
        client: client,
        fetcher: _StubFetcher(
          const AllCaptionsResult(
            error:
                'All profiles failed:\nWEB: TimeoutException after 0:00:10: timed out',
          ),
        ),
      );
      expect(timeoutResult.failureReason, AnalyticsFailureReason.timeout);

      final networkResult = await runFetch(
        client: client,
        fetcher: _StubFetcher(
          const AllCaptionsResult(
            error:
                'All profiles failed:\nWEB: SocketException: refused\nANDROID: TimeoutException: timed out',
          ),
        ),
      );
      expect(networkResult.failureReason, AnalyticsFailureReason.network);

      final resolveResult = await TranscriptRepository(
        db,
        youtubeTranscripts: client,
        youtubeFetcher: _StubFetcher(
          const AllCaptionsResult(
            error: 'All profiles failed:\nWEB: TimeoutException: timed out',
          ),
        ),
      ).resolveOnOpen('v-yt', forceCloud: true);
      expect(resolveResult.failureReason, AnalyticsFailureReason.timeout);
    });

    test('classifies Enjoy API failures onto analytics reasons', () async {
      final now = DateTime.utc(2026, 1, 1);
      await db.videoDao.insertRow(
        VideoRow(
          id: 'v-api',
          vid: 'local-api',
          provider: 'user',
          title: 'API',
          durationSeconds: 10,
          language: 'en',
          createdAt: now,
          updatedAt: now,
        ),
      );

      final cases = <(Object, AnalyticsFailureReason)>[
        (TimeoutException('timed out'), AnalyticsFailureReason.timeout),
        (const NetworkFailure('offline'), AnalyticsFailureReason.network),
        (const CreditsFailure('no credits'), AnalyticsFailureReason.credits),
      ];
      for (final (error, expected) in cases) {
        final result = await TranscriptRepository(
          db,
          transcriptApi: _ThrowingTranscriptApi(error: error),
        ).resolveOnOpen('v-api', forceCloud: true);
        expect(result.uiStatus, TranscriptFetchStatus.error);
        expect(result.cloud.failureReason, expected);
        expect(result.failureReason, expected);
      }

      final localResult = await TranscriptRepository(
        db,
        transcriptApi: _ThrowingTranscriptApi(
          response: const [
            {'id': 'bad-row'},
          ],
        ),
      ).fetchCloudTranscripts('v-api', force: true);
      expect(localResult.status, TranscriptCloudFetchStatus.error);
      expect(localResult.failureReason, AnalyticsFailureReason.local);
    });

    test(
      'bypassCache skips the worker reads and re-uploads direct tracks with out-of-enum sources normalized to official',
      () async {
        await _insertYoutubeVideo(db);
        final client = _RecordingWorkerClient(cachedTranscript: _cachedBody());
        final fetcher = _StubFetcher(
          const AllCaptionsResult(
            results: [
              CaptionFetchResult(
                subtitles: [
                  TranscriptLine(text: 'direct', startMs: 0, durationMs: 900),
                ],
                source: 'manual',
                language: 'en',
                fetchProfile: 'WEB',
              ),
            ],
            fetchProfile: 'WEB',
          ),
        );

        final result = await runFetch(
          bypassCache: true,
          client: client,
          fetcher: fetcher,
        );

        expect(result.status, TranscriptCloudFetchStatus.success);
        expect(result.storedCount, 1);
        expect(client.getCachedTranscriptCalls, isEmpty);
        expect(client.listCalls, isEmpty);
        await pumpEventQueue();
        expect(client.uploads, [
          (videoId: _kVid, language: 'en', source: 'official', lineCount: 1),
        ]);
      },
    );

    test(
      'non-bare vid falls back to the playback id parsed from mediaUrl',
      () async {
        await _insertYoutubeVideo(
          db,
          vid: 'not-an-id',
          mediaUrl: 'https://www.youtube.com/watch?v=$_kVid',
        );
        final client = _RecordingWorkerClient(cachedTranscript: _cachedBody());
        final fetcher = _StubFetcher(
          const AllCaptionsResult(error: 'must not be called'),
        );

        final result = await runFetch(client: client, fetcher: fetcher);

        expect(result.status, TranscriptCloudFetchStatus.success);
        expect(client.getCachedTranscriptCalls.single.videoId, _kVid);
      },
    );
  });
}
