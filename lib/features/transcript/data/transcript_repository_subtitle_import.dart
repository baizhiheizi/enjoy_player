part of 'transcript_repository.dart';

/// External subtitle sources for [TranscriptRepository]: adjacent sidecar
/// `.srt` / `.vtt` / `.ass` / `.ssa` discovery for local files, user-supplied
/// subtitle import with charset detection and bilingual track splitting, and
/// embedded-stream extraction via ffmpeg.
extension _TranscriptRepositorySubtitleImport on TranscriptRepository {
  /// Internal step of [resolveOnOpen]: imports matching sidecar subtitle
  /// files next to a local media file.
  ///
  /// Returns the number of newly imported sidecar files.
  Future<int> _importSidecarSubtitles(
    String mediaId, {
    String? nativeLanguage,
    String? learningLanguage,
  }) async {
    final source = await resolvePlayableSource(_db, mediaId);
    if (source is! LocalFilePlayableSource) return 0;
    final scopeToken = source.scopeToken;
    try {
      final tt = await dexieTargetTypeForId(_db, mediaId);
      if (tt == null) return 0;

      final sidecars = await discoverSidecarSubtitleFiles(
        fileFromLocalUri(source.uri).uri.toString(),
      );
      if (sidecars.isEmpty) return 0;

      final existingRows = await _db.transcriptDao.listForTarget(tt, mediaId);
      final existingIds = <String>{
        for (final row in existingRows)
          if (row.source == 'user') row.id,
      };
      final existingLabels = <String>{
        for (final row in existingRows)
          if (row.source == 'user' && row.label.isNotEmpty) row.label,
      };

      var imported = 0;
      for (final file in sidecars) {
        final name = p.basename(file.path);
        final language = languageHintFromSubtitleFileName(name);
        final baseLabel = p.basenameWithoutExtension(name);
        const trackSource = 'user';
        final id = enjoyTranscriptId(
          targetType: tt,
          targetId: mediaId,
          language: language,
          source: trackSource,
        );
        if (existingIds.contains(id) ||
            (language == 'und' && existingLabels.contains(baseLabel))) {
          continue;
        }

        final readSidecarBytes = _readSidecarBytes;
        final bytes = readSidecarBytes != null
            ? await readSidecarBytes(file.path)
            : await file.readAsBytes();
        final decoded = await decodeSubtitleBytesGated(bytes);
        final lower = name.toLowerCase();
        final isAss = lower.endsWith('.ass') || lower.endsWith('.ssa');

        final BilingualSplitResult split;
        if (isAss) {
          final events = await SubtitleParserFacade.parseAssEventsGated(
            decoded.text,
          );
          split = await splitBilingualAssEventsGated(
            events,
            learningLanguage: learningLanguage,
            nativeLanguage: nativeLanguage,
          );
        } else {
          final lines = await const SubtitleParserFacade().parseWithHintGated(
            decoded.text,
            fileName: name,
          );
          split = await splitBilingualLinesGated(
            lines,
            learningLanguage: learningLanguage,
            nativeLanguage: nativeLanguage,
          );
        }
        if (split.isBilingual) {
          final primaryLang = split.detectedPrimaryLanguage ?? language;
          final primaryId = enjoyTranscriptId(
            targetType: tt,
            targetId: mediaId,
            language: primaryLang,
            source: trackSource,
          );
          if (existingIds.contains(primaryId)) continue;
          final secondaryLang =
              split.detectedSecondaryLanguage ?? nativeLanguage ?? 'und';
          await _importSubtitleLines(
            mediaId: mediaId,
            primaryLines: split.primaryLines,
            primaryLanguage: primaryLang,
            primaryLabel: baseLabel,
            secondaryLines: split.secondaryLines,
            secondaryLanguage: secondaryLang,
            secondaryLabel: baseLabel,
            overrideActiveTracks: false,
          );
          existingIds.add(primaryId);
          if (split.secondaryLines.isNotEmpty) {
            final resolvedSecondaryLang = secondaryLang.trim().isNotEmpty
                ? secondaryLang.trim()
                : 'und';
            final finalSecondaryLang = resolvedSecondaryLang == primaryLang
                ? '$resolvedSecondaryLang-2'
                : resolvedSecondaryLang;
            existingIds.add(
              enjoyTranscriptId(
                targetType: tt,
                targetId: mediaId,
                language: finalSecondaryLang,
                source: trackSource,
              ),
            );
          }
          imported++;
          continue;
        }

        await _importSubtitleLines(
          mediaId: mediaId,
          primaryLines: split.primaryLines,
          primaryLanguage: language,
          primaryLabel: baseLabel,
          overrideActiveTracks: false,
        );
        existingIds.add(id);
        imported++;
      }
      return imported;
    } finally {
      if (scopeToken != null) {
        await SecurityScopedBookmarkChannel.releaseBookmark(scopeToken);
      }
    }
  }

  Future<void> _importSubtitle({
    required String mediaId,
    required XFile file,
    required String language,
    String? label,
  }) async {
    final tt = await dexieTargetTypeForId(_db, mediaId);
    if (tt == null) return;
    final bytes = await file.readAsBytes();
    final decoded = await decodeSubtitleBytesGated(bytes);
    final lines = await const SubtitleParserFacade().parseWithHintGated(
      decoded.text,
      fileName: file.name,
    );
    await _importSubtitleLines(
      mediaId: mediaId,
      primaryLines: lines,
      primaryLanguage: language,
      primaryLabel: label ?? p.basenameWithoutExtension(file.name),
    );
  }

  Future<void> _importSubtitleLines({
    required String mediaId,
    required List<TranscriptLine> primaryLines,
    required String primaryLanguage,
    String? primaryLabel,
    List<TranscriptLine>? secondaryLines,
    String? secondaryLanguage,
    String? secondaryLabel,
    bool overrideActiveTracks = true,
  }) async {
    final tt = await dexieTargetTypeForId(_db, mediaId);
    if (tt == null) return;

    const source = 'user';
    final primaryId = enjoyTranscriptId(
      targetType: tt,
      targetId: mediaId,
      language: primaryLanguage,
      source: source,
    );
    final now = DateTime.now();
    await _upsertTranscriptTrack(
      id: primaryId,
      targetType: tt,
      targetId: mediaId,
      language: primaryLanguage,
      source: source,
      lines: primaryLines,
      label: primaryLabel ?? '',
      createdAt: now,
    );
    if (overrideActiveTracks) {
      await setActiveTranscript(mediaId, primaryId);
    } else {
      await selectAndAssignPrimaryTranscript(
        _db,
        targetType: tt,
        mediaId: mediaId,
        preferredTrackId: primaryId,
      );
    }

    if (secondaryLines != null && secondaryLines.isNotEmpty) {
      var resolvedSecondaryLang =
          (secondaryLanguage?.trim().isNotEmpty ?? false)
          ? secondaryLanguage!.trim()
          : 'und';
      if (resolvedSecondaryLang == primaryLanguage) {
        resolvedSecondaryLang = '$resolvedSecondaryLang-2';
      }
      final secondaryId = enjoyTranscriptId(
        targetType: tt,
        targetId: mediaId,
        language: resolvedSecondaryLang,
        source: source,
      );
      await _upsertTranscriptTrack(
        id: secondaryId,
        targetType: tt,
        targetId: mediaId,
        language: resolvedSecondaryLang,
        source: source,
        lines: secondaryLines,
        label: secondaryLabel ?? primaryLabel ?? '',
        createdAt: now,
      );
      if (overrideActiveTracks) {
        await setSecondaryTranscript(mediaId, secondaryId);
      } else {
        final session = await _db.echoSessionDao.getLatestForTarget(
          tt,
          mediaId,
        );
        final currentSecondaryId = session?.secondaryTranscriptId;
        final hasExistingSecondary =
            currentSecondaryId != null &&
            currentSecondaryId.isNotEmpty &&
            await _db.transcriptDao.getById(currentSecondaryId) != null;
        if (!hasExistingSecondary) {
          await setSecondaryTranscript(mediaId, secondaryId);
        }
      }
    }
  }

  Future<int> _autoDetectLocalSubtitlesIfMissing(
    String mediaId, {
    String? nativeLanguage,
    String? learningLanguage,
  }) async {
    final tt = await dexieTargetTypeForId(_db, mediaId);
    if (tt == null) return 0;

    final before = await _db.transcriptDao.listForTarget(tt, mediaId);
    if (before.isNotEmpty) return 0;

    var imported = 0;
    try {
      imported += await _importSidecarSubtitles(
        mediaId,
        nativeLanguage: nativeLanguage,
        learningLanguage: learningLanguage,
      );
    } on Object catch (e, st) {
      _log.warning('sidecar subtitle auto-detect failed for $mediaId', e, st);
    }

    final afterSidecar = await _db.transcriptDao.listForTarget(tt, mediaId);
    if (afterSidecar.isNotEmpty || tt != 'Video') return imported;

    final source = await resolvePlayableSource(_db, mediaId);
    if (source case LocalFilePlayableSource(:final uri, :final scopeToken)) {
      try {
        imported += await _extractEmbeddedTracks(
          mediaId: mediaId,
          sourceUri: uri,
        );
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
    return imported;
  }

  Future<int> _extractEmbeddedTracks({
    required String mediaId,
    required String sourceUri,
    List<mk.SubtitleTrack> playerSubtitleTracks = const [],
  }) async {
    final tt = await dexieTargetTypeForId(_db, mediaId);
    if (tt == null) return 0;

    final existing = await _db.transcriptDao.listForTarget(tt, mediaId);
    final existingIndices = existing
        .where((r) => r.trackIndex != null)
        .map((r) => r.trackIndex!)
        .toSet();

    final extracted = await _embeddedSubtitleService.extractTracks(
      targetId: mediaId,
      targetTypeDexie: tt,
      mediaSourceUri: sourceUri,
      tracks: playerSubtitleTracks,
      existingTrackIndices: existingIndices,
    );

    if (extracted.isEmpty) return 0;

    for (final row in extracted) {
      await _db.transcriptDao.upsert(row);
    }

    await selectAndAssignPrimaryTranscript(
      _db,
      targetType: tt,
      mediaId: mediaId,
      preferredTrackId: extracted.first.id,
    );

    return extracted.length;
  }
}
