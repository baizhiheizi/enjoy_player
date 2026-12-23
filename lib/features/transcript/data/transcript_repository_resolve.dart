part of 'transcript_repository.dart';

/// Open-time transcript resolution for [TranscriptRepository]: primary
/// assignment, sidecar import kickoff, cloud fetch kickoff, and
/// fetch-outcome persistence behind [TranscriptRepository.resolveOnOpen].
extension _TranscriptRepositoryResolve on TranscriptRepository {
  Future<TranscriptResolveResult> _resolveOnOpen(
    String mediaId, {
    bool forceCloud = false,
    bool fetchCloud = true,
    bool bypassCache = false,
    bool preferVideoLanguagePrimary = false,
    String? nativeLanguage,
    String? learningLanguage,
  }) async {
    final tt = await dexieTargetTypeForId(_db, mediaId);
    if (tt == null) {
      return const TranscriptResolveResult(hasTracks: false);
    }

    await selectAndAssignPrimaryTranscript(
      _db,
      targetType: tt,
      mediaId: mediaId,
    );
    try {
      await _importSidecarSubtitles(
        mediaId,
        nativeLanguage: nativeLanguage,
        learningLanguage: learningLanguage,
      );
    } on Object catch (e, st) {
      _log.warning('sidecar subtitle import failed for $mediaId', e, st);
    }
    await selectAndAssignPrimaryTranscript(
      _db,
      targetType: tt,
      mediaId: mediaId,
    );

    final afterSidecar = await _db.transcriptDao.listForTarget(tt, mediaId);
    if (afterSidecar.isEmpty && tt == 'Video') {
      final source = await resolvePlayableSource(_db, mediaId);
      if (source case LocalFilePlayableSource(:final uri, :final scopeToken)) {
        try {
          await _extractEmbeddedTracks(mediaId: mediaId, sourceUri: uri);
        } on Object catch (e, st) {
          _log.warning(
            'embedded subtitle auto-extract failed for $mediaId',
            e,
            st,
          );
        } finally {
          if (scopeToken != null) {
            await SecurityScopedBookmarkChannel.releaseBookmark(scopeToken);
          }
        }
      }
    }

    TranscriptCloudFetchResult cloud = const TranscriptCloudFetchResult(
      status: TranscriptCloudFetchStatus.skipped,
    );
    if (fetchCloud) {
      cloud = await fetchCloudTranscripts(
        mediaId,
        force: forceCloud,
        bypassCache: bypassCache,
        preferVideoLanguagePrimary: preferVideoLanguagePrimary,
        nativeLanguage: nativeLanguage,
        learningLanguage: learningLanguage,
      );
      await selectAndAssignPrimaryTranscript(
        _db,
        targetType: tt,
        mediaId: mediaId,
      );
    }

    final hasTracks = (await _db.transcriptDao.listForTarget(
      tt,
      mediaId,
    )).isNotEmpty;
    final result = TranscriptResolveResult(
      hasTracks: hasTracks,
      cloud: cloud,
      errorMessage: cloud.status == TranscriptCloudFetchStatus.error
          ? cloud.errorMessage
          : null,
      failureReason: cloud.status == TranscriptCloudFetchStatus.error
          ? cloud.failureReason
          : null,
      detectedLanguage: cloud.detectedLanguage,
    );

    if (fetchCloud && cloud.status != TranscriptCloudFetchStatus.skipped) {
      await _persistFetchOutcome(tt, mediaId, result);
    }

    return result;
  }

  Future<void> _persistFetchOutcome(
    String targetType,
    String mediaId,
    TranscriptResolveResult result,
  ) async {
    final now = DateTime.now();
    final status = result.uiStatus;
    if (status == TranscriptFetchStatus.loading ||
        status == TranscriptFetchStatus.idle) {
      return;
    }

    final lastStatus = result.cloud.isPartialFallback
        ? 'fallback'
        : TranscriptFetchUiState.toPersisted(status);
    await _db.transcriptFetchStateDao.upsertOutcome(
      targetType: targetType,
      targetId: mediaId,
      lastFetchedAt: now,
      lastStatus: lastStatus,
      lastError: result.errorMessage,
    );
  }
}
