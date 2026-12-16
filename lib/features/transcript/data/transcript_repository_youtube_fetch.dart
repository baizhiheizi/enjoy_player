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
            final freshVideo =
                await MediaRegistry(_db).getVideoById(mediaId) ?? video;
            final freshLang = freshVideo.language.trim();
            await _pickYoutubePrimary(
              mediaId: mediaId,
              videoLanguage: freshLang.isEmpty ? null : freshLang,
              learningLanguage: learningLanguage,
              preferVideoLanguagePrimary: preferVideoLanguagePrimary,
            );
            return const TranscriptCloudFetchResult(
              status: TranscriptCloudFetchStatus.success,
              storedCount: 1,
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
              final freshVideo =
                  await MediaRegistry(_db).getVideoById(mediaId) ?? video;
              final freshLang = freshVideo.language.trim();
              await _pickYoutubePrimary(
                mediaId: mediaId,
                videoLanguage: freshLang.isEmpty ? null : freshLang,
                learningLanguage: learningLanguage,
                preferVideoLanguagePrimary: preferVideoLanguagePrimary,
              );
              return TranscriptCloudFetchResult(
                status: TranscriptCloudFetchStatus.success,
                storedCount: storedCount,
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
            final freshVideo =
                await MediaRegistry(_db).getVideoById(mediaId) ?? video;
            final freshLang = freshVideo.language.trim();
            final picked = await _pickYoutubePrimary(
              mediaId: mediaId,
              videoLanguage: freshLang.isEmpty ? null : freshLang,
              learningLanguage: learningLanguage,
              preferVideoLanguagePrimary: preferVideoLanguagePrimary,
            );
            final detectedLanguage = await _maybeBackfillVideoLanguage(
              mediaId: mediaId,
              picked: picked,
            );
            return TranscriptCloudFetchResult(
              status: TranscriptCloudFetchStatus.success,
              storedCount: storedCount,
              detectedLanguage: detectedLanguage,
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

    final freshVideo = await MediaRegistry(_db).getVideoById(mediaId) ?? video;
    final freshLang = freshVideo.language.trim();
    final picked = await _pickYoutubePrimary(
      mediaId: mediaId,
      videoLanguage: freshLang.isEmpty ? null : freshLang,
      learningLanguage: learningLanguage,
      preferVideoLanguagePrimary: preferVideoLanguagePrimary,
    );
    final detectedLanguage = await _maybeBackfillVideoLanguage(
      mediaId: mediaId,
      picked: picked,
    );

    return TranscriptCloudFetchResult(
      status: TranscriptCloudFetchStatus.success,
      storedCount: storedCount,
      detectedLanguage: detectedLanguage,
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
    final freshVideo = await MediaRegistry(_db).getVideoById(mediaId) ?? video;
    final freshLang = freshVideo.language.trim();
    final picked = await _pickYoutubePrimary(
      mediaId: mediaId,
      videoLanguage: freshLang.isEmpty ? null : freshLang,
      learningLanguage: learningLanguage,
      preferVideoLanguagePrimary: preferVideoLanguagePrimary,
    );
    final detectedLanguage = await _maybeBackfillVideoLanguage(
      mediaId: mediaId,
      picked: picked,
    );
    _log.info(
      'YouTube Tier 1 fallback served $storedCount cached track(s) for '
      '$mediaId after Tier 2 miss/failure',
    );
    return TranscriptCloudFetchResult(
      status: TranscriptCloudFetchStatus.success,
      storedCount: storedCount,
      detectedLanguage: detectedLanguage,
      isPartialFallback: true,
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
        final job = await SyncQueueJob.snapshotUpsert(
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

  /// Chooses a primary transcript for a YouTube media row based on the
  /// video's content language, falling back to the user's learning
  /// language, then to source priority.
  ///
  /// Honors an existing user-picked primary: when the session already
  /// references a row that still exists, it is preserved unless
  /// [preferVideoLanguagePrimary] is true (explicit language-change reload) or
  /// the live persisted fetch state at pick time is still `'fallback'`, and a
  /// track matching [videoLanguage] is now available.
  Future<TranscriptRow?> _pickYoutubePrimary({
    required String mediaId,
    required String? videoLanguage,
    required String? learningLanguage,
    bool preferVideoLanguagePrimary = false,
  }) async {
    final rows = await _db.transcriptDao.listForTarget('Video', mediaId);
    if (rows.isEmpty) return null;

    final session = await _db.echoSessionDao.getLatestForTarget(
      'Video',
      mediaId,
    );
    final videoMatch = _bestByLanguage(rows, videoLanguage);
    if (_primaryTranscriptStillResolved(session?.transcriptId, rows)) {
      final currentFetchState = await _readCloudFetchState(mediaId);
      final canUpgradePrimary =
          preferVideoLanguagePrimary ||
          currentFetchState?.lastStatus == 'fallback';
      if (canUpgradePrimary &&
          videoMatch != null &&
          videoMatch.id != session!.transcriptId) {
        await _db.echoSessionDao.updatePrimaryTranscriptForTarget(
          'Video',
          mediaId,
          videoMatch.id,
        );
        return videoMatch;
      }
      return rows.firstWhere((r) => r.id == session!.transcriptId);
    }

    final learningMatch = videoMatch == null
        ? _bestByLanguage(rows, learningLanguage)
        : null;
    final picked =
        videoMatch ??
        learningMatch ??
        () {
          final sorted = [...rows];
          _sortTranscriptRows(sorted);
          return sorted.first;
        }();

    await _db.echoSessionDao.updatePrimaryTranscriptForTarget(
      'Video',
      mediaId,
      picked.id,
    );
    return picked;
  }

  /// Returns the best row whose [TranscriptRow.language] matches [language]
  /// under [matchesLanguageBroad], ranked by source priority then createdAt.
  /// Returns null when no row matches.
  TranscriptRow? _bestByLanguage(List<TranscriptRow> rows, String? language) {
    if (language == null || language.isEmpty) return null;
    final filtered = rows
        .where((r) => matchesLanguageBroad(r.language, language))
        .toList();
    if (filtered.isEmpty) return null;
    _sortTranscriptRows(filtered);
    return filtered.first;
  }
}
