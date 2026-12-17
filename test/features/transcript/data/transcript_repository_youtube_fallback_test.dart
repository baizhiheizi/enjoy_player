/// Unit tests for the YouTube fallback chain in `TranscriptRepository`.
///
/// Covers:
///   * F1 — Tier 2 (direct InnerTube) runs even when `videos.language` is
///     `und` / empty; Tier 1 (worker cache) is skipped in that case.
///   * F2 — Language-aware primary picker: video language wins over
///     learning language wins over source priority.
///   * F3 — Failed worker upload enqueues a durable sync_queue retry row.
///   * F4 — YoutubeCaptionFetcher timedtext GET carries the profile UA
///     and a Referer header.
///
/// Each test uses a unique `mediaId` so cross-test row leakage from the
/// shared `NativeDatabase.memory()` executor cannot affect assertions.
library;

import 'dart:async';
import 'dart:convert';

import 'package:cross_file/cross_file.dart';
import 'package:drift/native.dart';
import 'package:enjoy_player/data/api/api_client.dart';
import 'package:enjoy_player/data/api/services/ai/ai_api_providers.dart';
import 'package:enjoy_player/data/api/services/ai/youtube_transcripts_api.dart';
import 'package:enjoy_player/data/api/services/api_providers.dart';
import 'package:enjoy_player/data/api/services/transcript_api.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/data/db/media_registry.dart';
import 'package:enjoy_player/data/files/file_storage.dart';
import 'package:enjoy_player/data/subtitle/transcript_line.dart';
import 'package:enjoy_player/features/library/application/library_repository_provider.dart';
import 'package:enjoy_player/features/library/data/library_repository.dart';
import 'package:enjoy_player/features/sync/application/sync_providers.dart';
import 'package:enjoy_player/features/sync/data/sync_queue_repository.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';
import 'package:enjoy_player/features/transcript/application/transcript_repository_provider.dart';
import 'package:enjoy_player/features/transcript/data/client_profile.dart';
import 'package:enjoy_player/features/transcript/data/youtube_caption_fetcher.dart';
import 'package:enjoy_player/features/transcript/data/youtube_profiles_provider.dart';
import 'package:enjoy_player/features/transcript/domain/transcript_fetch_status.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _FakeTranscriptsApi implements YoutubeTranscriptsClient {
  _FakeTranscriptsApi({
    Map<String, Map<String, dynamic>>? cacheHits,
    Map<String, List<Map<String, dynamic>>>? listedTracks,
    this.uploadShouldFail = false,
    this.onGetCached,
  }) : cacheHits = cacheHits ?? <String, Map<String, dynamic>>{},
       listedTracks = listedTracks ?? <String, List<Map<String, dynamic>>>{};

  final Map<String, Map<String, dynamic>> cacheHits;
  final Map<String, List<Map<String, dynamic>>> listedTracks;
  bool uploadShouldFail;
  final Future<void> Function(String videoId, String language)? onGetCached;

  final List<({String videoId, String language})> getCalls = [];
  final List<String> listCalls = [];

  final List<({String videoId, String language, String source, int lineCount})>
  uploads = [];

  /// Completes the moment the first `uploadTranscript` call records into
  /// [uploads]. Lets a test await the producer-side fire-and-forget upload
  /// instead of polling `DateTime.now()` against a wall-clock deadline
  /// (issue #774 flake-debt class).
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
    final key = '$videoId/$language';
    return cacheHits[key];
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
      lineCount: timeline.length,
    ));
    if (!firstUpload.isCompleted) firstUpload.complete();
    return !uploadShouldFail;
  }

  @override
  Future<List<Map<String, dynamic>>> fetchClientProfiles() async =>
      <Map<String, dynamic>>[];
}

class _StubYoutubeCaptionFetcher extends YoutubeCaptionFetcher {
  _StubYoutubeCaptionFetcher({required AllCaptionsResult result})
    : _nextResult = result,
      super(httpClient: http.Client(), profiles: kBuiltInClientProfiles);

  final AllCaptionsResult _nextResult;
  int calls = 0;
  String? lastPreferredLang;

  @override
  Future<AllCaptionsResult> fetchAllSubtitles({
    required String videoId,
    String preferredLang = 'en',
  }) async {
    calls++;
    lastPreferredLang = preferredLang;
    return _nextResult;
  }
}

class _DynamicYoutubeCaptionFetcher extends YoutubeCaptionFetcher {
  _DynamicYoutubeCaptionFetcher(this._onFetch)
    : super(httpClient: http.Client(), profiles: kBuiltInClientProfiles);

  final Future<AllCaptionsResult> Function(int callIndex) _onFetch;
  int calls = 0;

  @override
  Future<AllCaptionsResult> fetchAllSubtitles({
    required String videoId,
    String preferredLang = 'en',
  }) async {
    calls++;
    return _onFetch(calls);
  }
}

VideoRow _video({
  required String id,
  String language = 'en-US',
  String? syncStatus,
}) {
  final now = DateTime.utc(2026, 7, 14);
  return VideoRow(
    id: id,
    vid: 'tIgO_Sjh3tQ',
    provider: 'youtube',
    title: 't',
    description: null,
    thumbnailUrl: null,
    durationSeconds: 0,
    language: language,
    source: 'youtube',
    localUri: null,
    md5: null,
    size: 0,
    mediaUrl: 'https://www.youtube.com/watch?v=tIgO_Sjh3tQ',
    syncStatus: syncStatus,
    serverUpdatedAt: null,
    createdAt: now,
    updatedAt: now,
  );
}

CaptionFetchResult _track({
  required String language,
  String source = 'official',
  String text = 'hello',
}) {
  return CaptionFetchResult(
    subtitles: [TranscriptLine(text: text, startMs: 0, durationMs: 1000)],
    source: source,
    language: language,
    fetchProfile: 'ios',
  );
}

Future<void> _drain() async {
  for (var i = 0; i < 4; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

Future<List<SyncQueueRow>> _waitForQueue(AppDatabase db) async {
  final deadline = DateTime.now().add(const Duration(seconds: 2));
  List<SyncQueueRow> queued = const [];
  while (queued.isEmpty && DateTime.now().isBefore(deadline)) {
    queued = await db.syncQueueDao.peekBatch();
    if (queued.isEmpty) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
  }
  return queued;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('_fetchYoutubeTranscriptsWithFallback', () {
    late AppDatabase db;

    setUp(() {
      db = AppDatabase(executor: NativeDatabase.memory());
    });

    tearDown(() async {
      await db.close();
    });

    test('F1: Tier 2 still runs when videos.language is "und"', () async {
      const mediaId = 'v-und';
      await db.videoDao.insertRow(_video(id: mediaId, language: 'und'));
      final api = _FakeTranscriptsApi();
      final fetcher = _StubYoutubeCaptionFetcher(
        result: AllCaptionsResult(
          results: [
            _track(language: 'en', text: 'en'),
            _track(language: 'es', text: 'es'),
          ],
        ),
      );
      final repo = TranscriptRepository(
        db,
        youtubeTranscripts: api,
        youtubeFetcher: fetcher,
      );

      final result = await repo.fetchCloudTranscripts(mediaId, force: true);
      expect(result.status, TranscriptCloudFetchStatus.success);
      expect(result.storedCount, 2);
      expect(fetcher.calls, 1);
      expect(fetcher.lastPreferredLang, '');

      final rows = await db.transcriptDao.listForTarget('Video', mediaId);
      expect(rows.map((r) => r.language).toSet(), {'en', 'es'});
    });

    test('F1: empty language skips Tier 1 worker GET, runs Tier 2', () async {
      const mediaId = 'v-empty';
      await db.videoDao.insertRow(_video(id: mediaId, language: ''));
      final api = _FakeTranscriptsApi();
      final fetcher = _StubYoutubeCaptionFetcher(
        result: AllCaptionsResult(results: [_track(language: 'ja')]),
      );
      final repo = TranscriptRepository(
        db,
        youtubeTranscripts: api,
        youtubeFetcher: fetcher,
      );

      await repo.fetchCloudTranscripts(mediaId, force: true);

      expect(fetcher.calls, 1);
      expect(fetcher.lastPreferredLang, '');
    });

    test(
      'F2: primary picker prefers video language over learning language',
      () async {
        const mediaId = 'v-pick-video';
        await db.videoDao.insertRow(_video(id: mediaId, language: 'es-ES'));
        final api = _FakeTranscriptsApi();
        final fetcher = _StubYoutubeCaptionFetcher(
          result: AllCaptionsResult(
            results: [
              _track(language: 'en', text: 'en'),
              _track(language: 'es', text: 'es'),
            ],
          ),
        );
        final repo = TranscriptRepository(
          db,
          youtubeTranscripts: api,
          youtubeFetcher: fetcher,
        );

        await repo.fetchCloudTranscripts(
          mediaId,
          force: true,
          learningLanguage: 'en-US',
        );

        final session = await db.echoSessionDao.getLatestForTarget(
          'Video',
          mediaId,
        );
        expect(session?.transcriptId, isNotNull);
        final rows = await db.transcriptDao.listForTarget('Video', mediaId);
        final picked = rows.firstWhere((r) => r.id == session!.transcriptId);
        expect(picked.language, 'es');
      },
    );

    test(
      'F2: primary picker falls back to learning language when no video match',
      () async {
        const mediaId = 'v-pick-learn';
        await db.videoDao.insertRow(_video(id: mediaId, language: 'ko-KR'));
        final api = _FakeTranscriptsApi();
        final fetcher = _StubYoutubeCaptionFetcher(
          result: AllCaptionsResult(
            results: [
              _track(language: 'fr', text: 'fr'),
              _track(language: 'en', text: 'en'),
              _track(language: 'de', text: 'de'),
            ],
          ),
        );
        final repo = TranscriptRepository(
          db,
          youtubeTranscripts: api,
          youtubeFetcher: fetcher,
        );

        await repo.fetchCloudTranscripts(
          mediaId,
          force: true,
          learningLanguage: 'en-US',
        );

        final session = await db.echoSessionDao.getLatestForTarget(
          'Video',
          mediaId,
        );
        final rows = await db.transcriptDao.listForTarget('Video', mediaId);
        final picked = rows.firstWhere((r) => r.id == session!.transcriptId);
        expect(picked.language, 'en');
      },
    );

    test(
      'F2: primary picker falls back to source priority when no language match',
      () async {
        const mediaId = 'v-pick-source';
        await db.videoDao.insertRow(_video(id: mediaId, language: 'ko-KR'));
        final api = _FakeTranscriptsApi();
        final fetcher = _StubYoutubeCaptionFetcher(
          result: AllCaptionsResult(
            results: [
              _track(language: 'fr', text: 'fr', source: 'user'),
              _track(language: 'ja', text: 'ja', source: 'official'),
            ],
          ),
        );
        final repo = TranscriptRepository(
          db,
          youtubeTranscripts: api,
          youtubeFetcher: fetcher,
        );

        await repo.fetchCloudTranscripts(
          mediaId,
          force: true,
          learningLanguage: 'de-DE',
        );

        final session = await db.echoSessionDao.getLatestForTarget(
          'Video',
          mediaId,
        );
        final rows = await db.transcriptDao.listForTarget('Video', mediaId);
        final picked = rows.firstWhere((r) => r.id == session!.transcriptId);
        expect(picked.language, 'ja');
      },
    );

    test(
      'F2: existing user-picked primary is preserved over language picker',
      () async {
        const mediaId = 'v-user-pick';
        await db.videoDao.insertRow(_video(id: mediaId, language: 'es-ES'));
        final api = _FakeTranscriptsApi();
        final fetcher = _StubYoutubeCaptionFetcher(
          result: AllCaptionsResult(
            results: [
              _track(language: 'es'),
              _track(language: 'en'),
            ],
          ),
        );
        final repo = TranscriptRepository(
          db,
          youtubeTranscripts: api,
          youtubeFetcher: fetcher,
        );

        await repo.importSubtitle(
          mediaId: mediaId,
          file: XFile.fromData(
            utf8.encode('1\n00:00:00,000 --> 00:00:01,000\nHello'),
            name: 'clip.en.srt',
          ),
          language: 'en',
          label: 'manual en',
        );

        final before = await db.echoSessionDao.getLatestForTarget(
          'Video',
          mediaId,
        );
        expect(before?.transcriptId, isNotNull);

        await repo.fetchCloudTranscripts(mediaId, force: true);

        final after = await db.echoSessionDao.getLatestForTarget(
          'Video',
          mediaId,
        );
        expect(after?.transcriptId, before?.transcriptId);
      },
    );

    test('F3: failed worker upload enqueues a sync_queue retry row', () async {
      const mediaId = 'v-retry';
      await db.videoDao.insertRow(_video(id: mediaId, language: 'en-US'));
      final api = _FakeTranscriptsApi(uploadShouldFail: true);
      final fetcher = _StubYoutubeCaptionFetcher(
        result: AllCaptionsResult(results: [_track(language: 'en')]),
      );
      final queue = SyncQueueRepository(db);
      final repo = TranscriptRepository(
        db,
        youtubeTranscripts: api,
        youtubeFetcher: fetcher,
        enqueueJob: (job) => queue.addJob(job),
      );

      await repo.fetchCloudTranscripts(mediaId, force: true);
      await _drain();

      await api.firstUpload.future.timeout(
        const Duration(seconds: 2),
        onTimeout: () => throw StateError(
          'producer did not call uploadTranscript within 2s',
        ),
      );
      expect(api.uploads, hasLength(1));

      final queued = await _waitForQueue(db);
      expect(queued, hasLength(1));
      expect(queued.single.entityType, 'video');
      expect(queued.single.entityId, 'tIgO_Sjh3tQ/en');
      expect(queued.single.action, 'update');
      final payload = jsonDecode(queued.single.payloadJson!);
      expect(payload['kind'], 'youtube_upload');
      expect(payload['videoId'], 'tIgO_Sjh3tQ');
      expect(payload['language'], 'en');
    });

    test(
      'F3: repeated failed uploads dedup to one queue row, latest timeline wins',
      () async {
        const mediaId = 'v-retry-dedup';
        await db.videoDao.insertRow(_video(id: mediaId, language: 'en-US'));
        final api = _FakeTranscriptsApi(uploadShouldFail: true);
        final queue = SyncQueueRepository(db);

        for (final text in ['stale', 'fresh']) {
          final fetcher = _StubYoutubeCaptionFetcher(
            result: AllCaptionsResult(
              results: [_track(language: 'en', text: text)],
            ),
          );
          final repo = TranscriptRepository(
            db,
            youtubeTranscripts: api,
            youtubeFetcher: fetcher,
            enqueueJob: (job) => queue.addJob(job),
          );
          await repo.fetchCloudTranscripts(mediaId, force: true);
          await _drain();
        }

        final deadline = DateTime.now().add(const Duration(seconds: 2));
        while (api.uploads.length < 2 && DateTime.now().isBefore(deadline)) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
        expect(api.uploads, hasLength(2));

        final queued = await _waitForQueue(db);
        expect(queued, hasLength(1));
        expect(queued.single.entityId, 'tIgO_Sjh3tQ/en');
        final payload = jsonDecode(queued.single.payloadJson!);
        expect(payload['timeline'], [
          {'text': 'fresh', 'start': 0, 'duration': 1000},
        ]);
      },
    );

    test('F3: unwired enqueue seam throws StateError instead of silently '
        'dropping the retry', () async {
      const mediaId = 'v-retry-unwired';
      await db.videoDao.insertRow(_video(id: mediaId, language: 'en-US'));
      final api = _FakeTranscriptsApi(uploadShouldFail: true);
      final fetcher = _StubYoutubeCaptionFetcher(
        result: AllCaptionsResult(results: [_track(language: 'en')]),
      );
      final repo = TranscriptRepository(
        db,
        youtubeTranscripts: api,
        youtubeFetcher: fetcher,
      );

      final uncaught = Completer<Object>();
      runZonedGuarded(
        () {
          unawaited(repo.fetchCloudTranscripts(mediaId, force: true));
        },
        (Object error, StackTrace stack) {
          if (!uncaught.isCompleted) uncaught.complete(error);
        },
      );

      final error = await uncaught.future.timeout(const Duration(seconds: 3));
      expect(error, isA<StateError>());
      expect(error.toString(), contains('sync enqueue seam not wired'));
      expect(api.uploads, hasLength(1));
      expect(
        await db.syncQueueDao.peekBatch(limit: 1000),
        isEmpty,
        reason: 'nothing reached addJob — the throw fires before persist',
      );
    });

    test(
      'F3: empty InnerTube result skips upload retry (nothing to enqueue)',
      () async {
        const mediaId = 'v-empty-t2';
        await db.videoDao.insertRow(_video(id: mediaId, language: 'en-US'));
        final api = _FakeTranscriptsApi(uploadShouldFail: true);
        final fetcher = _StubYoutubeCaptionFetcher(
          result: const AllCaptionsResult(results: []),
        );
        final repo = TranscriptRepository(
          db,
          youtubeTranscripts: api,
          youtubeFetcher: fetcher,
        );

        await repo.fetchCloudTranscripts(mediaId, force: true);
        await _drain();

        final queuedAll = await db.syncQueueDao.peekBatch(limit: 1000);
        final queued = queuedAll
            .where((r) => r.entityId.startsWith('$mediaId/'))
            .toList();
        expect(queued, isEmpty);
        expect(api.uploads, isEmpty);
      },
    );

    test(
      'videos.language "und" hits Tier 1 list cache, picks learning language, '
      'and backfills video language without calling Tier 2',
      () async {
        const mediaId = 'v-und-list-hit';
        await db.videoDao.insertRow(_video(id: mediaId, language: 'und'));
        final api = _FakeTranscriptsApi(
          listedTracks: {
            'tIgO_Sjh3tQ': [
              {
                'language': 'es',
                'source': 'official',
                'timeline': [
                  {'text': 'hola', 'start': 0, 'duration': 1000},
                ],
              },
              {
                'language': 'en',
                'source': 'official',
                'timeline': [
                  {'text': 'hello', 'start': 0, 'duration': 1000},
                ],
              },
            ],
          },
        );
        final fetcher = _StubYoutubeCaptionFetcher(
          result: const AllCaptionsResult(results: []),
        );
        final repo = TranscriptRepository(
          db,
          youtubeTranscripts: api,
          youtubeFetcher: fetcher,
        );

        final result = await repo.fetchCloudTranscripts(
          mediaId,
          learningLanguage: 'en-US',
        );

        expect(result.status, TranscriptCloudFetchStatus.success);
        expect(result.storedCount, 2);
        expect(result.detectedLanguage, 'en-US');
        expect(api.getCalls, isEmpty);
        expect(api.listCalls, ['tIgO_Sjh3tQ']);
        expect(fetcher.calls, 0);

        final updated = await MediaRegistry(db).getVideoById(mediaId);
        expect(updated?.language, 'en-US');
      },
    );

    test(
      'videos.language "und" falls back to Tier 2 on list miss and backfills '
      'video language',
      () async {
        const mediaId = 'v-und-t2-backfill';
        await db.videoDao.insertRow(
          _video(id: mediaId, language: 'und', syncStatus: 'synced'),
        );
        final api = _FakeTranscriptsApi();
        final fetcher = _StubYoutubeCaptionFetcher(
          result: AllCaptionsResult(
            results: [_track(language: 'ja', text: 'こんにちは')],
          ),
        );
        final queue = SyncQueueRepository(db);
        final repo = TranscriptRepository(
          db,
          youtubeTranscripts: api,
          youtubeFetcher: fetcher,
          enqueueJob: (job) => queue.addJob(job),
        );

        final result = await repo.fetchCloudTranscripts(mediaId);

        expect(result.status, TranscriptCloudFetchStatus.success);
        expect(result.detectedLanguage, 'ja-JP');
        expect(fetcher.calls, 1);

        final updated = await MediaRegistry(db).getVideoById(mediaId);
        expect(updated?.language, 'ja-JP');

        final queued = await db.syncQueueDao.peekBatch(limit: 20);
        expect(
          queued.any((q) => q.entityType == 'video' && q.entityId == mediaId),
          isTrue,
        );
      },
    );

    test(
      'known video language falls back to Tier 1 list cache on exact miss for '
      'broad subtag match',
      () async {
        const mediaId = 'v-broad-list-hit';
        await db.videoDao.insertRow(_video(id: mediaId, language: 'en-US'));
        final api = _FakeTranscriptsApi(
          listedTracks: {
            'tIgO_Sjh3tQ': [
              {
                'language': 'en-GB',
                'source': 'official',
                'timeline': [
                  {'text': 'cheerio', 'start': 0, 'duration': 1000},
                ],
              },
            ],
          },
        );
        final fetcher = _StubYoutubeCaptionFetcher(
          result: const AllCaptionsResult(results: []),
        );
        final repo = TranscriptRepository(
          db,
          youtubeTranscripts: api,
          youtubeFetcher: fetcher,
        );

        final result = await repo.fetchCloudTranscripts(mediaId);

        expect(result.status, TranscriptCloudFetchStatus.success);
        expect(result.detectedLanguage, isNull);
        expect(api.getCalls, hasLength(1));
        expect(api.listCalls, ['tIgO_Sjh3tQ']);
        expect(fetcher.calls, 0);

        final updated = await MediaRegistry(db).getVideoById(mediaId);
        expect(updated?.language, 'en-US');
      },
    );

    test(
      'known video language serves non-matching cached track when Tier 2 fails',
      () async {
        const mediaId = 'v-fallback-cache';
        await db.videoDao.insertRow(_video(id: mediaId, language: 'es-ES'));
        final api = _FakeTranscriptsApi(
          listedTracks: {
            'tIgO_Sjh3tQ': [
              {
                'language': 'en',
                'source': 'official',
                'timeline': [
                  {'text': 'fallback hello', 'start': 0, 'duration': 1000},
                ],
              },
            ],
          },
        );
        final fetcher = _StubYoutubeCaptionFetcher(
          result: const AllCaptionsResult(error: 'network timeout'),
        );
        final repo = TranscriptRepository(
          db,
          youtubeTranscripts: api,
          youtubeFetcher: fetcher,
        );

        final result = await repo.fetchCloudTranscripts(mediaId);

        expect(result.status, TranscriptCloudFetchStatus.success);
        expect(result.storedCount, 1);
        expect(fetcher.calls, 1);
        final rows = await db.transcriptDao.listForTarget('Video', mediaId);
        expect(rows.single.language, 'en');
      },
    );

    test(
      'force with bypassCache=false hits Tier 1 cache while bypassCache=true '
      'skips Tier 1 and runs Tier 2',
      () async {
        const mediaId = 'v-bypass-cache';
        await db.videoDao.insertRow(_video(id: mediaId, language: 'en-US'));
        final api = _FakeTranscriptsApi(
          cacheHits: {
            'tIgO_Sjh3tQ/en': {
              'language': 'en',
              'source': 'official',
              'timeline': [
                {'text': 'from cache', 'start': 0, 'duration': 1000},
              ],
            },
          },
        );
        final fetcher = _StubYoutubeCaptionFetcher(
          result: AllCaptionsResult(
            results: [_track(language: 'en', text: 'from innertube')],
          ),
        );
        final repo = TranscriptRepository(
          db,
          youtubeTranscripts: api,
          youtubeFetcher: fetcher,
        );

        final retryResult = await repo.fetchCloudTranscripts(
          mediaId,
          force: true,
          bypassCache: false,
        );
        expect(retryResult.status, TranscriptCloudFetchStatus.success);
        expect(fetcher.calls, 0);

        final refreshResult = await repo.fetchCloudTranscripts(
          mediaId,
          force: true,
          bypassCache: true,
        );
        expect(refreshResult.status, TranscriptCloudFetchStatus.success);
        expect(fetcher.calls, 1);
      },
    );

    test(
      'concurrent language edit during Tier 2 prevents stale backfill overwrite '
      'and guides primary selection',
      () async {
        const mediaId = 'v-concurrent-edit';
        await db.videoDao.insertRow(
          _video(id: mediaId, language: 'und', syncStatus: 'synced'),
        );
        final api = _FakeTranscriptsApi();
        final fetcher = _DynamicYoutubeCaptionFetcher((_) async {
          await MediaRegistry(db).updateLanguage(mediaId, 'es-ES');
          return AllCaptionsResult(
            results: [
              _track(language: 'en', text: 'english'),
              _track(language: 'es', text: 'espanol'),
            ],
          );
        });
        final queue = SyncQueueRepository(db);
        final repo = TranscriptRepository(
          db,
          youtubeTranscripts: api,
          youtubeFetcher: fetcher,
          enqueueJob: (job) => queue.addJob(job),
        );

        final result = await repo.fetchCloudTranscripts(mediaId);

        expect(result.status, TranscriptCloudFetchStatus.success);
        expect(result.detectedLanguage, isNull);

        final updated = await MediaRegistry(db).getVideoById(mediaId);
        expect(updated?.language, 'es-ES');

        final queued = await db.syncQueueDao.peekBatch(limit: 20);
        expect(
          queued.where((q) => q.entityType == 'video' && q.entityId == mediaId),
          isEmpty,
        );

        final session = await db.echoSessionDao.getLatestForTarget(
          'Video',
          mediaId,
        );
        final rows = await db.transcriptDao.listForTarget('Video', mediaId);
        final picked = rows.firstWhere((r) => r.id == session!.transcriptId);
        expect(picked.language, 'es');
      },
    );

    test('partial fallback persists "fallback" state, stays retryable, and '
        'upgrades primary once requested language arrives', () async {
      const mediaId = 'v-partial-fallback-upgrade';
      await db.videoDao.insertRow(_video(id: mediaId, language: 'es-ES'));
      final api = _FakeTranscriptsApi(
        listedTracks: {
          'tIgO_Sjh3tQ': [
            {
              'language': 'en',
              'source': 'official',
              'timeline': [
                {'text': 'fallback en', 'start': 0, 'duration': 1000},
              ],
            },
          ],
        },
      );
      final fetcher = _DynamicYoutubeCaptionFetcher((attempt) async {
        if (attempt == 1) {
          return const AllCaptionsResult(error: 'transient failure');
        }
        return AllCaptionsResult(
          results: [
            _track(language: 'en', text: 'english'),
            _track(language: 'es', text: 'espanol'),
          ],
        );
      });
      final repo = TranscriptRepository(
        db,
        youtubeTranscripts: api,
        youtubeFetcher: fetcher,
      );

      final first = await repo.resolveOnOpen(mediaId);
      expect(first.hasTracks, isTrue);
      expect(first.uiStatus, TranscriptFetchStatus.success);
      expect(first.cloud.isPartialFallback, isTrue);
      expect(await repo.isCloudFetchSkippable(mediaId), isFalse);

      final fetchRowAfterFirst = await repo.readCloudFetchState(mediaId);
      expect(fetchRowAfterFirst?.lastStatus, 'fallback');

      final second = await repo.resolveOnOpen(mediaId);
      expect(fetcher.calls, 2);
      expect(second.cloud.isPartialFallback, isFalse);
      expect(await repo.isCloudFetchSkippable(mediaId), isTrue);

      final fetchRowAfterSecond = await repo.readCloudFetchState(mediaId);
      expect(fetchRowAfterSecond?.lastStatus, 'success');

      final session = await db.echoSessionDao.getLatestForTarget(
        'Video',
        mediaId,
      );
      final rows = await db.transcriptDao.listForTarget('Video', mediaId);
      final picked = rows.firstWhere((r) => r.id == session!.transcriptId);
      expect(picked.language, 'es');
    });

    test(
      'explicit user primary selection clears "fallback" state so future opens '
      'preserve the chosen track',
      () async {
        const mediaId = 'v-fallback-user-pick';
        await db.videoDao.insertRow(_video(id: mediaId, language: 'es-ES'));
        final api = _FakeTranscriptsApi(
          listedTracks: {
            'tIgO_Sjh3tQ': [
              {
                'language': 'en',
                'source': 'official',
                'timeline': [
                  {'text': 'fallback en', 'start': 0, 'duration': 1000},
                ],
              },
            ],
          },
        );
        final fetcher = _StubYoutubeCaptionFetcher(
          result: const AllCaptionsResult(error: 'transient failure'),
        );
        final repo = TranscriptRepository(
          db,
          youtubeTranscripts: api,
          youtubeFetcher: fetcher,
        );

        await repo.resolveOnOpen(mediaId);
        expect(
          (await repo.readCloudFetchState(mediaId))?.lastStatus,
          'fallback',
        );

        final rows = await db.transcriptDao.listForTarget('Video', mediaId);
        await repo.setActiveTranscript(mediaId, rows.single.id);

        expect(
          (await repo.readCloudFetchState(mediaId))?.lastStatus,
          'success',
        );
        expect(await repo.isCloudFetchSkippable(mediaId), isTrue);
      },
    );

    test(
      'en exact-hit in flight edited to es followed by reload upgrades primary '
      'to es',
      () async {
        const mediaId = 'v-edit-during-en-hit';
        await db.videoDao.insertRow(_video(id: mediaId, language: 'en-US'));
        final enStarted = Completer<void>();
        final enRelease = Completer<void>();
        final api = _FakeTranscriptsApi(
          cacheHits: {
            'tIgO_Sjh3tQ/en': {
              'language': 'en',
              'source': 'official',
              'timeline': [
                {'text': 'english', 'start': 0, 'duration': 1000},
              ],
            },
            'tIgO_Sjh3tQ/es': {
              'language': 'es',
              'source': 'official',
              'timeline': [
                {'text': 'espanol', 'start': 0, 'duration': 1000},
              ],
            },
          },
          onGetCached: (videoId, language) async {
            if (language == 'en') {
              if (!enStarted.isCompleted) enStarted.complete();
              await enRelease.future;
            }
          },
        );
        final repo = TranscriptRepository(db, youtubeTranscripts: api);

        final staleFuture = repo.resolveOnOpen(mediaId);
        await enStarted.future;

        await MediaRegistry(db).updateLanguage(mediaId, 'es-ES');
        await db.transcriptFetchStateDao.clearForTarget('Video', mediaId);

        enRelease.complete();
        await staleFuture;

        expect(
          (await repo.readCloudFetchState(mediaId))?.lastStatus,
          'success',
        );

        await repo.resolveOnOpen(
          mediaId,
          forceCloud: true,
          bypassCache: false,
          preferVideoLanguagePrimary: true,
        );

        final session = await db.echoSessionDao.getLatestForTarget(
          'Video',
          mediaId,
        );
        final rows = await db.transcriptDao.listForTarget('Video', mediaId);
        final picked = rows.firstWhere((r) => r.id == session!.transcriptId);
        expect(picked.language, 'es');
      },
    );

    test(
      'explicit CC pick during fallback-retry Tier 2 fetch is preserved',
      () async {
        const mediaId = 'v-explicit-pick-mid-retry';
        await db.videoDao.insertRow(_video(id: mediaId, language: 'es-ES'));
        final api = _FakeTranscriptsApi(
          listedTracks: {
            'tIgO_Sjh3tQ': [
              {
                'language': 'en',
                'source': 'official',
                'timeline': [
                  {'text': 'fallback en', 'start': 0, 'duration': 1000},
                ],
              },
            ],
          },
        );
        late final TranscriptRepository repo;
        final fetcher = _DynamicYoutubeCaptionFetcher((attempt) async {
          if (attempt == 1) {
            return const AllCaptionsResult(error: 'transient failure');
          }
          final existingRows = await db.transcriptDao.listForTarget(
            'Video',
            mediaId,
          );
          final enRow = existingRows.firstWhere((r) => r.language == 'en');
          await repo.setActiveTranscript(mediaId, enRow.id);
          return AllCaptionsResult(
            results: [
              _track(language: 'en', text: 'english'),
              _track(language: 'es', text: 'espanol'),
            ],
          );
        });
        repo = TranscriptRepository(
          db,
          youtubeTranscripts: api,
          youtubeFetcher: fetcher,
        );

        await repo.resolveOnOpen(mediaId);
        expect(
          (await repo.readCloudFetchState(mediaId))?.lastStatus,
          'fallback',
        );

        await repo.resolveOnOpen(mediaId);
        expect(fetcher.calls, 2);

        final session = await db.echoSessionDao.getLatestForTarget(
          'Video',
          mediaId,
        );
        final rows = await db.transcriptDao.listForTarget('Video', mediaId);
        final picked = rows.firstWhere((r) => r.id == session!.transcriptId);
        expect(picked.language, 'en');
      },
    );

    test(
      'unsupported worker caption language tag is not backfilled onto video',
      () async {
        const mediaId = 'v-unsupported-tag';
        await db.videoDao.insertRow(_video(id: mediaId, language: 'und'));
        final api = _FakeTranscriptsApi(
          listedTracks: {
            'tIgO_Sjh3tQ': [
              {
                'language': 'xx-ZZ',
                'source': 'official',
                'timeline': [
                  {'text': 'mystery', 'start': 0, 'duration': 1000},
                ],
              },
            ],
          },
        );
        final repo = TranscriptRepository(db, youtubeTranscripts: api);

        final result = await repo.fetchCloudTranscripts(mediaId);
        expect(result.status, TranscriptCloudFetchStatus.success);
        expect(result.detectedLanguage, isNull);

        final updated = await MediaRegistry(db).getVideoById(mediaId);
        expect(updated?.language, 'und');
      },
    );

    test(
      'non-focus catalog caption languages backfill onto "und" video',
      () async {
        const deMediaId = 'v-backfill-de';
        const zhMediaId = 'v-backfill-zh';
        await db.videoDao.insertRow(_video(id: deMediaId, language: 'und'));
        await db.videoDao.insertRow(_video(id: zhMediaId, language: 'und'));
        final api = _FakeTranscriptsApi(
          listedTracks: {
            'tIgO_Sjh3tQ': [
              {
                'language': 'de',
                'source': 'official',
                'timeline': [
                  {'text': 'hallo', 'start': 0, 'duration': 1000},
                ],
              },
            ],
          },
        );
        final repo = TranscriptRepository(db, youtubeTranscripts: api);

        final deResult = await repo.fetchCloudTranscripts(deMediaId);
        expect(deResult.status, TranscriptCloudFetchStatus.success);
        expect(deResult.detectedLanguage, 'de-DE');
        expect(
          (await MediaRegistry(db).getVideoById(deMediaId))?.language,
          'de-DE',
        );

        final zhApi = _FakeTranscriptsApi(
          listedTracks: {
            'tIgO_Sjh3tQ': [
              {
                'language': 'zh-CN',
                'source': 'official',
                'timeline': [
                  {'text': '你好', 'start': 0, 'duration': 1000},
                ],
              },
            ],
          },
        );
        final zhRepo = TranscriptRepository(db, youtubeTranscripts: zhApi);

        final zhResult = await zhRepo.fetchCloudTranscripts(zhMediaId);
        expect(zhResult.status, TranscriptCloudFetchStatus.success);
        expect(zhResult.detectedLanguage, 'zh-CN');
        expect(
          (await MediaRegistry(db).getVideoById(zhMediaId))?.language,
          'zh-CN',
        );
      },
    );

    test(
      'fallback cached tracks forward preferVideoLanguagePrimary on reload',
      () async {
        const mediaId = 'v-fallback-prefer-primary';
        await db.videoDao.insertRow(_video(id: mediaId, language: 'fr-FR'));
        final api = _FakeTranscriptsApi(
          cacheHits: {
            'tIgO_Sjh3tQ/fr': {
              'language': 'fr',
              'source': 'official',
              'timeline': [
                {'text': 'bonjour', 'start': 0, 'duration': 1000},
              ],
            },
          },
          listedTracks: {
            'tIgO_Sjh3tQ': [
              {
                'language': 'en',
                'source': 'official',
                'timeline': [
                  {'text': 'english fallback', 'start': 0, 'duration': 1000},
                ],
              },
            ],
          },
        );
        final fetcher = _DynamicYoutubeCaptionFetcher((_) async {
          await MediaRegistry(db).updateLanguage(mediaId, 'en-US');
          return const AllCaptionsResult(error: 'network timeout');
        });
        final repo = TranscriptRepository(
          db,
          youtubeTranscripts: api,
          youtubeFetcher: fetcher,
        );

        await repo.resolveOnOpen(mediaId);
        await MediaRegistry(db).updateLanguage(mediaId, 'es-ES');
        await db.transcriptFetchStateDao.clearForTarget('Video', mediaId);

        final reload = await repo.resolveOnOpen(
          mediaId,
          forceCloud: true,
          bypassCache: false,
          preferVideoLanguagePrimary: true,
        );
        expect(reload.cloud.isPartialFallback, isTrue);

        final session = await db.echoSessionDao.getLatestForTarget(
          'Video',
          mediaId,
        );
        final rows = await db.transcriptDao.listForTarget('Video', mediaId);
        final picked = rows.firstWhere((r) => r.id == session!.transcriptId);
        expect(picked.language, 'en');
      },
    );

    test(
      'backfillVideoLanguage seam is invoked by unified finalizer across Tier 1, Tier 2, and fallback',
      () async {
        final calls = <(String mediaId, String language)>[];

        const tier1Media = 'v-seam-tier1';
        await db.videoDao.insertRow(_video(id: tier1Media, language: 'und'));
        final tier1Repo = TranscriptRepository(
          db,
          youtubeTranscripts: _FakeTranscriptsApi(
            listedTracks: {
              'tIgO_Sjh3tQ': [
                {
                  'language': 'en',
                  'source': 'official',
                  'timeline': [
                    {'text': 't1', 'start': 0, 'duration': 1000},
                  ],
                },
              ],
            },
          ),
          backfillVideoLanguage: (mediaId, language) async {
            calls.add((mediaId, language));
            return language;
          },
        );
        final tier1Res = await tier1Repo.fetchCloudTranscripts(tier1Media);
        expect(tier1Res.detectedLanguage, 'en-US');

        const tier2Media = 'v-seam-tier2';
        await db.videoDao.insertRow(_video(id: tier2Media, language: 'und'));
        final tier2Repo = TranscriptRepository(
          db,
          youtubeTranscripts: _FakeTranscriptsApi(),
          youtubeFetcher: _StubYoutubeCaptionFetcher(
            result: AllCaptionsResult(results: [_track(language: 'es')]),
          ),
          backfillVideoLanguage: (mediaId, language) async {
            calls.add((mediaId, language));
            return language;
          },
        );
        final tier2Res = await tier2Repo.fetchCloudTranscripts(tier2Media);
        expect(tier2Res.detectedLanguage, 'es-ES');

        const fallbackMedia = 'v-seam-fallback';
        await db.videoDao.insertRow(
          _video(id: fallbackMedia, language: 'fr-FR'),
        );
        final fallbackRepo = TranscriptRepository(
          db,
          youtubeTranscripts: _FakeTranscriptsApi(
            listedTracks: {
              'tIgO_Sjh3tQ': [
                {
                  'language': 'de',
                  'source': 'official',
                  'timeline': [
                    {'text': 'fb', 'start': 0, 'duration': 1000},
                  ],
                },
              ],
            },
          ),
          youtubeFetcher: _StubYoutubeCaptionFetcher(
            result: const AllCaptionsResult(error: 'blocked'),
          ),
          backfillVideoLanguage: (mediaId, language) async {
            calls.add((mediaId, language));
            return null;
          },
        );
        final fbRes = await fallbackRepo.fetchCloudTranscripts(fallbackMedia);
        expect(fbRes.isPartialFallback, isTrue);
        expect(fbRes.detectedLanguage, isNull);

        expect(calls, [
          (tier1Media, 'en-US'),
          (tier2Media, 'es-ES'),
          (fallbackMedia, 'de-DE'),
        ]);
      },
    );

    test('transcriptRepositoryProvider wires backfillVideoLanguage to '
        'MediaLibraryRepository.patchVideoLanguageIfUnknown', () async {
      const mediaId = 'v-provider-backfill';
      await db.videoDao.insertRow(
        _video(id: mediaId, language: 'und', syncStatus: 'synced'),
      );
      final syncCalls = <(SyncEntityType, String, SyncAction)>[];
      final libraryRepo = MediaLibraryRepository(
        db,
        FileStorage(),
        enqueueSync: (type, id, action) async {
          syncCalls.add((type, id, action));
        },
      );
      final dummyClient = ApiClient(
        httpClient: MockClient((_) async => http.Response('{}', 200)),
        getBaseUrl: () async => 'https://example.invalid',
        getAccessToken: () async => null,
      );
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          deviceGlobalAppDatabaseProvider.overrideWithValue(db),
          mediaLibraryRepositoryProvider.overrideWithValue(libraryRepo),
          transcriptApiProvider.overrideWithValue(TranscriptApi(dummyClient)),
          youtubeTranscriptsClientProvider.overrideWithValue(
            _FakeTranscriptsApi(
              listedTracks: {
                'tIgO_Sjh3tQ': [
                  {
                    'language': 'en',
                    'source': 'official',
                    'timeline': [
                      {'text': 'hello', 'start': 0, 'duration': 1000},
                    ],
                  },
                ],
              },
            ),
          ),
          youtubeProfilesProvider.overrideWith(
            (ref) async => resolveCaptionClientProfiles(const []),
          ),
          syncEnqueueJobProvider.overrideWithValue((_) async {}),
        ],
      );
      addTearDown(container.dispose);

      final repo = container.read(transcriptRepositoryProvider);
      final res = await repo.fetchCloudTranscripts(mediaId);

      expect(res.detectedLanguage, 'en-US');
      expect(
        (await MediaRegistry(db).getVideoById(mediaId))?.language,
        'en-US',
      );
      expect(syncCalls, [(SyncEntityType.video, mediaId, SyncAction.update)]);
    });

    test(
      'backfillVideoLanguage throw is isolated so fetch still succeeds',
      () async {
        const mediaId = 'v-seam-throws';
        await db.videoDao.insertRow(_video(id: mediaId, language: 'und'));
        final repo = TranscriptRepository(
          db,
          youtubeTranscripts: _FakeTranscriptsApi(
            listedTracks: {
              'tIgO_Sjh3tQ': [
                {
                  'language': 'en',
                  'source': 'official',
                  'timeline': [
                    {'text': 'ok', 'start': 0, 'duration': 1000},
                  ],
                },
              ],
            },
          ),
          backfillVideoLanguage: (_, _) =>
              Future.error(StateError('db closed')),
        );

        final res = await repo.resolveOnOpen(mediaId);
        expect(res.cloud.status, TranscriptCloudFetchStatus.success);
        expect(res.cloud.detectedLanguage, isNull);
        final fetchRow = await repo.readCloudFetchState(mediaId);
        expect(fetchRow?.lastStatus, 'success');
      },
    );
  });

  group('YoutubeCaptionFetcher timedtext UA', () {
    test('F4: timedtext GET sends the profile UA + Referer header', () async {
      const captionUrl = 'https://www.youtube.com/api/timedtext?v=test&lang=en';
      String? capturedUserAgent;
      String? capturedReferer;

      final mockClient = MockClient((request) async {
        if (request.method == 'POST') {
          return http.Response(
            jsonEncode({
              'playabilityStatus': {'status': 'OK'},
              'captions': {
                'playerCaptionsTracklistRenderer': {
                  'captionTracks': [
                    {
                      'baseUrl': captionUrl,
                      'vssId': '.en',
                      'languageCode': 'en',
                    },
                  ],
                },
              },
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        capturedUserAgent = request.headers['user-agent'];
        capturedReferer = request.headers['referer'];
        return http.Response(
          jsonEncode({
            'events': [
              {
                'tStartMs': 0,
                'dDurationMs': 1000,
                'segs': [
                  {'utf8': 'hi'},
                ],
                'aAppend': 0,
              },
            ],
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final fetcher = YoutubeCaptionFetcher(
        httpClient: mockClient,
        profiles: kBuiltInClientProfiles,
      );
      final result = await fetcher.fetchSubtitles(
        videoId: 'test1234567',
        lang: 'en',
      );
      expect(result.isSuccess, isTrue);

      expect(capturedUserAgent, isNotNull);
      expect(capturedUserAgent, contains('com.google.ios.youtube'));
      expect(capturedReferer, 'https://m.youtube.com/');
    });
  });
}
