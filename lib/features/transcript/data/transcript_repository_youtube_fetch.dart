part of 'transcript_repository.dart';

typedef _YoutubeFetchContext = ({
  String mediaId,
  VideoRow video,
  String workerVideoId,
  String videoLanguage,
  String? workerLanguage,
  bool preferVideoLanguagePrimary,
  String? learningLanguage,
});

typedef _WorkerCacheLookup = ({
  TranscriptCloudFetchResult? hit,
  List<Map<String, dynamic>> fallbackTracks,
});

const _emptyCachedTracks = <Map<String, dynamic>>[];

/// YouTube transcript fetching for [TranscriptRepository]: the three-tier
/// fallback chain (worker cache → direct InnerTube fetch), worker id /
/// caption-language resolution, and the post-fetch primary picker.
extension _TranscriptRepositoryYoutubeFetch on TranscriptRepository {
  /// Worker body `video_id` / `videoId`: prefer [VideoRow.vid] when it is an
  /// 11-character YouTube id; otherwise fall back to [youtubePlaybackVideoId].
  String _workerYoutubeVideoId(VideoRow video) {
    final v = video.vid.trim();
    if (bareYoutubeIdRegExp.hasMatch(v)) return v;
    final pb = youtubePlaybackVideoId(
      provider: video.provider,
      vid: video.vid,
      mediaUrl: video.mediaUrl,
      source: video.source,
    );
    return pb ?? v;
  }

  String? _workerCaptionLanguage(VideoRow video) {
    final lang = video.language.trim();
    if (kInvalidLanguageTags.contains(lang)) return null;
    return workerLanguageBase(lang);
  }

  /// Three-tier fallback chain for YouTube transcript fetching.
  ///
  /// Tier 1: Worker GET cache (skipped when [bypassCache] is true). When the
  /// video has a known content language, tries the language-scoped GET first
  /// and falls back to the video-wide list GET for broad-subtag matches or
  /// graceful offline/InnerTube-blocked fallback. When `videos.language` is
  /// empty / `und` / unknown, calls the video-wide list GET directly.
  /// Tier 2: Client-side direct YouTube fetch (bypasses worker).
  /// Every direct fetch uploads all tracks to the worker for caching.
  Future<TranscriptCloudFetchResult> _fetchYoutubeTranscriptsWithFallback({
    required String mediaId,
    required VideoRow video,
    required bool bypassCache,
    bool preferVideoLanguagePrimary = false,
    String? learningLanguage,
  }) async {
    final ctx = (
      mediaId: mediaId,
      video: video,
      workerVideoId: _workerYoutubeVideoId(video),
      videoLanguage: video.language.trim(),
      workerLanguage: _workerCaptionLanguage(video),
      preferVideoLanguagePrimary: preferVideoLanguagePrimary,
      learningLanguage: learningLanguage,
    );
    var fallbackCachedTracks = _emptyCachedTracks;

    if (!bypassCache) {
      final tier1 = await _lookupYoutubeWorkerCache(ctx);
      if (tier1.hit != null) return tier1.hit!;
      fallbackCachedTracks = tier1.fallbackTracks;
    }

    return _fetchYoutubeDirect(ctx, fallbackCachedTracks);
  }

  Future<_WorkerCacheLookup> _lookupYoutubeWorkerCache(
    _YoutubeFetchContext ctx,
  ) {
    final workerLanguage = ctx.workerLanguage;
    if (workerLanguage != null) {
      return _lookupWorkerCacheWithLanguage(ctx, workerLanguage);
    }
    return _lookupWorkerCacheUnknownLanguage(ctx);
  }

  Future<_WorkerCacheLookup> _lookupWorkerCacheWithLanguage(
    _YoutubeFetchContext ctx,
    String workerLanguage,
  ) async {
    final workerVideoId = ctx.workerVideoId;
    final videoLanguage = ctx.videoLanguage;
    _log.info(
      'YouTube Tier 1 (worker cache) GET '
      '$workerVideoId/$workerLanguage',
    );
    final cached = await _fetchWorkerCachedTranscript(
      videoId: workerVideoId,
      language: workerLanguage,
    );
    if (cached != null) {
      final stored = await _upsertWorkerCachedTranscript(
        mediaId: ctx.mediaId,
        response: cached,
        fallbackNow: DateTime.now(),
      );
      if (stored) {
        _log.info(
          'YouTube Tier 1 hit for $workerVideoId/$workerLanguage — '
          'using cached transcript (skipping InnerTube)',
        );
        return (
          hit: await _finalizeYoutubeTracks(ctx, 1),
          fallbackTracks: _emptyCachedTracks,
        );
      }
      _log.info(
        'YouTube Tier 1 returned a body but stored 0 lines for '
        '$workerVideoId/$workerLanguage — checking worker cache list',
      );
    }

    final listed = await _listWorkerCachedTranscripts(videoId: workerVideoId);
    if (listed.isEmpty) {
      _log.info(
        'YouTube Tier 1 miss for $workerVideoId/$workerLanguage — '
        'falling through to direct InnerTube fetch',
      );
      return (hit: null, fallbackTracks: _emptyCachedTracks);
    }

    final hasLanguageMatch = listed.any((track) {
      final trackLang = (track['language'] as String?)?.trim() ?? '';
      return trackLang.isNotEmpty &&
          matchesLanguageBroad(trackLang, videoLanguage);
    });
    if (!hasLanguageMatch) {
      _log.info(
        'YouTube Tier 1 list for $workerVideoId had ${listed.length} '
        'track(s) without $videoLanguage — trying direct InnerTube',
      );
      return (hit: null, fallbackTracks: listed);
    }

    final storedCount = await _upsertWorkerCachedTranscriptList(
      mediaId: ctx.mediaId,
      responses: listed,
      fallbackNow: DateTime.now(),
    );
    if (storedCount > 0) {
      _log.info(
        'YouTube Tier 1 list hit for $workerVideoId/$videoLanguage — '
        'stored $storedCount track(s) (skipping InnerTube)',
      );
      return (
        hit: await _finalizeYoutubeTracks(ctx, storedCount),
        fallbackTracks: _emptyCachedTracks,
      );
    }

    return (hit: null, fallbackTracks: _emptyCachedTracks);
  }

  Future<_WorkerCacheLookup> _lookupWorkerCacheUnknownLanguage(
    _YoutubeFetchContext ctx,
  ) async {
    final workerVideoId = ctx.workerVideoId;
    _log.info(
      'YouTube Tier 1 (worker cache) list GET $workerVideoId — '
      'videos.language is empty/"und"',
    );
    final listed = await _listWorkerCachedTranscripts(videoId: workerVideoId);
    if (listed.isNotEmpty) {
      final storedCount = await _upsertWorkerCachedTranscriptList(
        mediaId: ctx.mediaId,
        responses: listed,
        fallbackNow: DateTime.now(),
      );
      if (storedCount > 0) {
        _log.info(
          'YouTube Tier 1 list hit for $workerVideoId — '
          'stored $storedCount track(s) (skipping InnerTube)',
        );
        return (
          hit: await _finalizeYoutubeTracks(ctx, storedCount),
          fallbackTracks: _emptyCachedTracks,
        );
      }
    }
    _log.info(
      'YouTube Tier 1 list miss for $workerVideoId — '
      'falling through to direct InnerTube fetch',
    );
    return (hit: null, fallbackTracks: _emptyCachedTracks);
  }

  Future<TranscriptCloudFetchResult> _fetchYoutubeDirect(
    _YoutubeFetchContext ctx,
    List<Map<String, dynamic>> fallbackCachedTracks,
  ) async {
    Future<TranscriptCloudFetchResult> fallbackOr(
      TranscriptCloudFetchResult Function() onNoFallback,
    ) async {
      final fallbackResult = await _serveFallbackCachedTracks(
        ctx,
        fallbackCachedTracks,
      );
      return fallbackResult ?? onNoFallback();
    }

    final fetcher = _youtubeFetcher;
    if (fetcher == null) {
      return fallbackOr(() {
        _log.warning(
          'YouTube Tier 2 unavailable: YoutubeCaptionFetcher is not wired',
        );
        return const TranscriptCloudFetchResult(
          status: TranscriptCloudFetchStatus.skipped,
        );
      });
    }

    final learningLanguage = ctx.learningLanguage;
    final preferredLang =
        ctx.workerLanguage ??
        (learningLanguage != null &&
                !isUnknownMediaLanguageTag(learningLanguage)
            ? workerLanguageBase(learningLanguage)
            : '');
    final allResult = await fetcher.fetchAllSubtitles(
      videoId: ctx.workerVideoId,
      preferredLang: preferredLang,
    );

    if (!allResult.isSuccess) {
      return fallbackOr(() {
        _log.warning(
          'YouTube Tier 2 (direct InnerTube) failed for '
          '${ctx.workerVideoId}/$preferredLang: ${allResult.error}',
        );
        return TranscriptCloudFetchResult(
          status: TranscriptCloudFetchStatus.error,
          errorMessage: allResult.error ?? 'No captions available',
          failureReason: _youtubeCaptionFailureReason(allResult.error),
        );
      });
    }

    final storedCount = await _storeDirectYoutubeTracks(ctx, allResult.results);
    if (storedCount == 0) {
      return fallbackOr(() {
        _log.info(
          'YouTube Tier 2 succeeded profile=${allResult.fetchProfile} '
          'but stored 0 valid tracks for ${ctx.workerVideoId}/$preferredLang',
        );
        return const TranscriptCloudFetchResult(
          status: TranscriptCloudFetchStatus.empty,
        );
      });
    }

    _log.info(
      'YouTube Tier 2 stored $storedCount track(s) via '
      'profile=${allResult.fetchProfile} for ${ctx.workerVideoId}/$preferredLang; '
      'uploads dispatched to worker',
    );

    return _finalizeYoutubeTracks(ctx, storedCount);
  }

  Future<int> _storeDirectYoutubeTracks(
    _YoutubeFetchContext ctx,
    List<CaptionFetchResult> tracks,
  ) async {
    final now = DateTime.now();
    var storedCount = 0;

    for (final trackResult in tracks) {
      if (!trackResult.isSuccess || trackResult.subtitles.isEmpty) continue;
      if (trackResult.language.isEmpty) continue;

      final source = _normalizeSource(trackResult.source);
      final id = enjoyTranscriptId(
        targetType: 'Video',
        targetId: ctx.mediaId,
        language: trackResult.language,
        source: source,
      );
      await _upsertTranscriptTrack(
        id: id,
        targetType: 'Video',
        targetId: ctx.mediaId,
        language: trackResult.language,
        source: source,
        lines: trackResult.subtitles,
        label: 'YouTube captions (${trackResult.language})',
        createdAt: now,
      );
      storedCount++;

      _uploadToWorkerAfterDirectFetch(
        videoId: ctx.workerVideoId,
        language: trackResult.language,
        source: source,
        lines: trackResult.subtitles,
      );
    }

    return storedCount;
  }

  Future<TranscriptCloudFetchResult?> _serveFallbackCachedTracks(
    _YoutubeFetchContext ctx,
    List<Map<String, dynamic>> tracks,
  ) async {
    if (tracks.isEmpty) return null;
    final storedCount = await _upsertWorkerCachedTranscriptList(
      mediaId: ctx.mediaId,
      responses: tracks,
      fallbackNow: DateTime.now(),
    );
    if (storedCount == 0) return null;
    _log.info(
      'YouTube Tier 1 fallback served $storedCount cached track(s) for '
      '${ctx.mediaId} after Tier 2 miss/failure',
    );
    return _finalizeYoutubeTracks(ctx, storedCount, isPartialFallback: true);
  }

  Future<TranscriptCloudFetchResult> _finalizeYoutubeTracks(
    _YoutubeFetchContext ctx,
    int storedCount, {
    bool isPartialFallback = false,
  }) async {
    final freshVideo =
        await MediaRegistry(_db).getVideoById(ctx.mediaId) ?? ctx.video;
    final freshLang = freshVideo.language.trim();
    final selection = await selectAndAssignPrimaryTranscript(
      _db,
      targetType: 'Video',
      mediaId: ctx.mediaId,
      preferredLanguage: freshLang.isEmpty ? null : freshLang,
      fallbackLanguage: ctx.learningLanguage,
      canUpgradeCurrentPrimary: () async {
        if (ctx.preferVideoLanguagePrimary) return true;
        final currentFetchState = await _readCloudFetchState(ctx.mediaId);
        return currentFetchState?.lastStatus == 'fallback';
      },
    );
    final detectedLanguage = await _maybeBackfillVideoLanguage(
      mediaId: ctx.mediaId,
      picked: selection.row,
    );
    return TranscriptCloudFetchResult(
      status: TranscriptCloudFetchStatus.success,
      storedCount: storedCount,
      detectedLanguage: detectedLanguage,
      isPartialFallback: isPartialFallback,
    );
  }

  Future<String?> _maybeBackfillVideoLanguage({
    required String mediaId,
    required TranscriptRow? picked,
  }) async {
    if (picked == null || !isValidLanguageTag(picked.language)) return null;
    final canonical = canonicalMediaLanguageTag(picked.language);
    if (isUnknownMediaLanguageTag(canonical)) return null;
    final resolved = matchSupportedTag(kKnownLanguageTags, canonical);
    if (resolved == null) return null;

    final customBackfill = _backfillVideoLanguage;
    if (customBackfill != null) {
      try {
        return await customBackfill(mediaId, resolved);
      } on Object catch (e, st) {
        _log.warning('failed to backfill video language for $mediaId', e, st);
        return null;
      }
    }

    final updated = await MediaRegistry(
      _db,
    ).patchVideoLanguageIfUnknown(mediaId, resolved);
    if (!updated) return null;

    final fresh = await MediaRegistry(_db).getVideoById(mediaId);
    if (_enqueueSyncJob != null &&
        fresh != null &&
        fresh.syncStatus != null &&
        fresh.syncStatus!.trim().isNotEmpty) {
      try {
        final job = await snapshotUpsert(
          _db,
          SyncEntityType.video,
          mediaId,
          SyncAction.update,
        );
        if (job != null) {
          await _enqueueSyncJob(job);
        }
      } on Object catch (e, st) {
        _log.warning(
          'failed to enqueue language backfill sync for $mediaId',
          e,
          st,
        );
      }
    }
    return resolved;
  }
}

AnalyticsFailureReason _youtubeCaptionFailureReason(String? error) {
  if (error == null || error.trim().isEmpty) {
    return AnalyticsFailureReason.server;
  }
  final lines = error
      .split('\n')
      .map((line) => line.trim())
      .where(
        (line) =>
            line.isNotEmpty &&
            !line.startsWith('All profiles failed:') &&
            !line.startsWith('Hint:'),
      )
      .toList();
  if (lines.isEmpty) return AnalyticsFailureReason.server;
  if (lines.every((line) => line.contains('TimeoutException'))) {
    return AnalyticsFailureReason.timeout;
  }
  if (lines.every(
    (line) =>
        line.contains('SocketException') ||
        line.contains('TimeoutException') ||
        line.contains('HandshakeException') ||
        line.contains('ClientException'),
  )) {
    return AnalyticsFailureReason.network;
  }
  return AnalyticsFailureReason.server;
}
