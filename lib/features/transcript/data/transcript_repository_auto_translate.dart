part of 'transcript_repository.dart';

/// Auto-translate AI-track management for [TranscriptRepository]: durable
/// skeleton creation keyed to the primary transcript, debounced per-line
/// translated text writes (issue #810 D1 — one row rewrite per flush window
/// instead of one per line), and staleness detection against the current
/// primary.
extension _TranscriptRepositoryAutoTranslate on TranscriptRepository {
  Future<String?> _ensureAutoTranslateTrack({
    required String mediaId,
    required String primaryTranscriptId,
    required String targetLanguage,
    required List<TranscriptLine> primaryLines,
  }) async {
    final tt = await dexieTargetTypeForId(_db, mediaId);
    if (tt == null || primaryLines.isEmpty) return null;

    final id = autoTranslateAiTrackId(
      targetType: tt,
      mediaId: mediaId,
      targetLanguage: targetLanguage,
    );
    final existing = await _db.transcriptDao.getById(id);
    if (existing != null &&
        !isAutoTranslateTrackStale(
          aiReferenceId: existing.referenceId,
          primaryId: primaryTranscriptId,
          primaryLines: primaryLines,
          aiLines: linesForRow(existing),
        )) {
      return id;
    }

    _autoTranslateBuffer.clearTrack(id);
    final skeleton = buildAutoTranslateSkeleton(primaryLines);
    final now = DateTime.now();

    await _upsertTranscriptTrack(
      id: id,
      targetType: tt,
      targetId: mediaId,
      language: targetLanguage,
      source: 'ai',
      lines: skeleton,
      referenceId: primaryTranscriptId,
      label: existing?.label.isNotEmpty == true
          ? existing!.label
          : 'Auto translate ($targetLanguage)',
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );
    return id;
  }

  Future<void> _updateAutoTranslateLineText({
    required String aiTranscriptId,
    required int lineIndex,
    required String text,
    String? sourceKey,
  }) async {
    _autoTranslateBuffer.add(
      aiTranscriptId: aiTranscriptId,
      lineIndex: lineIndex,
      text: text,
      sourceKey: sourceKey,
    );
  }

  Future<void> _flushAutoTranslateWrites() => _autoTranslateBuffer.flush();

  Future<void> _applyAutoTranslateLines(
    String aiTranscriptId,
    Map<int, PendingAutoTranslateLine> updates,
  ) async {
    if (updates.isEmpty) return;
    final row = await _db.transcriptDao.getById(aiTranscriptId);
    if (row == null) return;
    final revision = _revisionOf(row);
    await _preloadLinesForRow(row, revision);
    final lines = [
      ..._linesCache.linesFor(
        rowId: row.id,
        revision: revision,
        timelineJson: row.timelineJson,
      ),
    ];
    var changed = false;
    for (final update in updates.entries) {
      final index = update.key;
      if (index < 0 || index >= lines.length) continue;
      lines[index] = AutoTranslateWriteBuffer.applyLineUpdate(
        lines[index],
        update.value,
      );
      changed = true;
    }
    if (!changed) return;
    final timelineJson = await encodeTimelineJsonGated(lines);
    final updatedRow = row.copyWith(
      timelineJson: timelineJson,
      updatedAt: DateTime.now(),
    );
    final persistedUpdatedAt = await _db.transcriptDao.upsert(updatedRow);
    _linesCache.store(
      rowId: aiTranscriptId,
      revision: (
        updatedAt: persistedUpdatedAt,
        jsonLength: timelineJsonCharacterCount(timelineJson),
      ),
      lines: List<TranscriptLine>.unmodifiable(lines),
    );
  }

  bool _isAutoTranslateTrackStale({
    required String? aiReferenceId,
    required String primaryId,
    required List<TranscriptLine> primaryLines,
    required List<TranscriptLine> aiLines,
  }) => isAutoTranslateTimelineStale(
    referencePrimaryId: aiReferenceId,
    primaryId: primaryId,
    primaryLines: primaryLines,
    aiLines: aiLines,
  );
}
