part of 'transcript_repository.dart';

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
    final workerVideoId = _workerYoutubeVideoId(video);
    final videoLanguage = video.language.trim();
    final workerLanguage = _workerCaptionLanguage(video);
    var fallbackCachedTracks = const <Map<String, dynamic>>[];

    if (!bypassCache) {
      if (workerLanguage != null) {
        _log.info(
          'YouTube Tier 1 (worker cache) GET '
          '$workerVideoId/$workerLanguage',
        );
        final cached = await _fetchWorkerCachedTranscript(
          videoId: workerVideoId,
          language: workerLanguage,
        );
        if (cached != null) {
          final result = await _upsertWorkerCachedTranscript(
            mediaId: mediaId,
            response: cached,
            fallbackNow: DateTime.now(),
          );
          if (result) {
            _log.info(
              'YouTube Tier 1 hit for $workerVideoId/$workerLanguage — '
              'using cached transcript (skipping InnerTube)',
            );
            return _finalizeYoutubeTracks(
              mediaId: mediaId,
              fallbackVideo: video,
              storedCount: 1,
              learningLanguage: learningLanguage,
              preferVideoLanguagePrimary: preferVideoLanguagePrimary,
            );
          }
          _log.info(
            'YouTube Tier 1 returned a body but stored 0 lines for '
            '$workerVideoId/$workerLanguage — checking worker cache list',
          );
        }

        final listed = await _listWorkerCachedTranscripts(
          videoId: workerVideoId,
        );
        if (listed.isNotEmpty) {
          final hasLanguageMatch = listed.any((track) {
            final trackLang = (track['language'] as String?)?.trim() ?? '';
            return trackLang.isNotEmpty &&
                matchesLanguageBroad(trackLang, videoLanguage);
          });
          if (hasLanguageMatch) {
            final storedCount = await _upsertWorkerCachedTranscriptList(
              mediaId: mediaId,
              responses: listed,
              fallbackNow: DateTime.now(),
            );
            if (storedCount > 0) {
              _log.info(
                'YouTube Tier 1 list hit for $workerVideoId/$videoLanguage — '
                'stored $storedCount track(s) (skipping InnerTube)',
              );
              return _finalizeYoutubeTracks(
                mediaId: mediaId,
                fallbackVideo: video,
                storedCount: storedCount,
                learningLanguage: learningLanguage,
                preferVideoLanguagePrimary: preferVideoLanguagePrimary,
              );
            }
          } else {
            fallbackCachedTracks = listed;
            _log.info(
              'YouTube Tier 1 list for $workerVideoId had ${listed.length} '
              'track(s) without $videoLanguage — trying direct InnerTube',
            );
          }
        } else {
          _log.info(
            'YouTube Tier 1 miss for $workerVideoId/$workerLanguage — '
            'falling through to direct InnerTube fetch',
          );
        }
      } else {
        _log.info(
          'YouTube Tier 1 (worker cache) list GET $workerVideoId — '
          'videos.language is empty/"und"',
        );
        final listed = await _listWorkerCachedTranscripts(
          videoId: workerVideoId,
        );
        if (listed.isNotEmpty) {
          final storedCount = await _upsertWorkerCachedTranscriptList(
            mediaId: mediaId,
            responses: listed,
            fallbackNow: DateTime.now(),
          );
          if (storedCount > 0) {
            _log.info(
              'YouTube Tier 1 list hit for $workerVideoId — '
              'stored $storedCount track(s) (skipping InnerTube)',
            );
            return _finalizeYoutubeTracks(
              mediaId: mediaId,
              fallbackVideo: video,
              storedCount: storedCount,
              learningLanguage: learningLanguage,
              preferVideoLanguagePrimary: preferVideoLanguagePrimary,
            );
          }
        }
        _log.info(
          'YouTube Tier 1 list miss for $workerVideoId — '
          'falling through to direct InnerTube fetch',
        );
      }
    }

    final fetcher = _youtubeFetcher;
    if (fetcher == null) {
      final fallbackResult = await _serveFallbackCachedTracks(
        mediaId: mediaId,
        video: video,
        tracks: fallbackCachedTracks,
        learningLanguage: learningLanguage,
        preferVideoLanguagePrimary: preferVideoLanguagePrimary,
      );
      if (fallbackResult != null) return fallbackResult;
      _log.warning(
        'YouTube Tier 2 unavailable: YoutubeCaptionFetcher is not wired',
      );
      return const TranscriptCloudFetchResult(
        status: TranscriptCloudFetchStatus.skipped,
      );
    }

    final preferredLang =
        workerLanguage ??
        (learningLanguage != null &&
                !isUnknownMediaLanguageTag(learningLanguage)
            ? workerLanguageBase(learningLanguage)
            : '');
    final allResult = await fetcher.fetchAllSubtitles(
      videoId: workerVideoId,
      preferredLang: preferredLang,
    );

    if (!allResult.isSuccess) {
      final fallbackResult = await _serveFallbackCachedTracks(
        mediaId: mediaId,
        video: video,
        tracks: fallbackCachedTracks,
        learningLanguage: learningLanguage,
        preferVideoLanguagePrimary: preferVideoLanguagePrimary,
      );
      if (fallbackResult != null) return fallbackResult;
      _log.warning(
        'YouTube Tier 2 (direct InnerTube) failed for '
        '$workerVideoId/$preferredLang: ${allResult.error}',
      );
      return TranscriptCloudFetchResult(
        status: TranscriptCloudFetchStatus.error,
        errorMessage: allResult.error ?? 'No captions available',
        failureReason: _youtubeCaptionFailureReason(allResult.error),
      );
    }

    final now = DateTime.now();
    var storedCount = 0;

    for (final trackResult in allResult.results) {
      if (!trackResult.isSuccess || trackResult.subtitles.isEmpty) continue;
      if (trackResult.language.isEmpty) continue;

      final source = _normalizeSource(trackResult.source);
      final id = enjoyTranscriptId(
        targetType: 'Video',
        targetId: mediaId,
        language: trackResult.language,
        source: source,
      );
      await _upsertTranscriptTrack(
        id: id,
        targetType: 'Video',
        targetId: mediaId,
        language: trackResult.language,
        source: source,
        lines: trackResult.subtitles,
        label: 'YouTube captions (${trackResult.language})',
        createdAt: now,
      );
      storedCount++;

      _uploadToWorkerAfterDirectFetch(
        videoId: workerVideoId,
        language: trackResult.language,
        source: source,
        lines: trackResult.subtitles,
      );
    }

    if (storedCount == 0) {
      final fallbackResult = await _serveFallbackCachedTracks(
        mediaId: mediaId,
        video: video,
        tracks: fallbackCachedTracks,
        learningLanguage: learningLanguage,
        preferVideoLanguagePrimary: preferVideoLanguagePrimary,
      );
      if (fallbackResult != null) return fallbackResult;
      _log.info(
        'YouTube Tier 2 succeeded profile=${allResult.fetchProfile} '
        'but stored 0 valid tracks for $workerVideoId/$preferredLang',
      );
      return const TranscriptCloudFetchResult(
        status: TranscriptCloudFetchStatus.empty,
      );
    }

    _log.info(
      'YouTube Tier 2 stored $storedCount track(s) via '
      'profile=${allResult.fetchProfile} for $workerVideoId/$preferredLang; '
      'uploads dispatched to worker',
    );

    return _finalizeYoutubeTracks(
      mediaId: mediaId,
      fallbackVideo: video,
      storedCount: storedCount,
      learningLanguage: learningLanguage,
      preferVideoLanguagePrimary: preferVideoLanguagePrimary,
    );
  }

  Future<TranscriptCloudFetchResult?> _serveFallbackCachedTracks({
    required String mediaId,
    required VideoRow video,
    required List<Map<String, dynamic>> tracks,
    required String? learningLanguage,
    bool preferVideoLanguagePrimary = false,
  }) async {
    if (tracks.isEmpty) return null;
    final storedCount = await _upsertWorkerCachedTranscriptList(
      mediaId: mediaId,
      responses: tracks,
      fallbackNow: DateTime.now(),
    );
    if (storedCount == 0) return null;
    _log.info(
      'YouTube Tier 1 fallback served $storedCount cached track(s) for '
      '$mediaId after Tier 2 miss/failure',
    );
    return _finalizeYoutubeTracks(
      mediaId: mediaId,
      fallbackVideo: video,
      storedCount: storedCount,
      learningLanguage: learningLanguage,
      preferVideoLanguagePrimary: preferVideoLanguagePrimary,
      isPartialFallback: true,
    );
  }

  Future<TranscriptCloudFetchResult> _finalizeYoutubeTracks({
    required String mediaId,
    required VideoRow fallbackVideo,
    required int storedCount,
    required String? learningLanguage,
    bool preferVideoLanguagePrimary = false,
    bool isPartialFallback = false,
  }) async {
    final freshVideo =
        await MediaRegistry(_db).getVideoById(mediaId) ?? fallbackVideo;
    final freshLang = freshVideo.language.trim();
    final selection = await selectAndAssignPrimaryTranscript(
      _db,
      targetType: 'Video',
      mediaId: mediaId,
      preferredLanguage: freshLang.isEmpty ? null : freshLang,
      fallbackLanguage: learningLanguage,
      canUpgradeCurrentPrimary: () async {
        if (preferVideoLanguagePrimary) return true;
        final currentFetchState = await _readCloudFetchState(mediaId);
        return currentFetchState?.lastStatus == 'fallback';
      },
    );
    final detectedLanguage = await _maybeBackfillVideoLanguage(
      mediaId: mediaId,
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
