part of 'craft_entries_controller.dart';

extension _CraftEntriesActions on CraftEntriesController {
  CraftEntryExportService get _exportService => CraftEntryExportService(
    env: _sessionEnv,
    ensureEntryAudioLease: _playbackCoordinator.ensureEntryAudioLease,
    readTimelineEnricher: () => _ref.read(craftTimelineEnricherProvider),
    readLibraryRepository: () => _ref.read(craftLibraryRepositoryProvider),
    readSaveOrShareFile: () => _saveOrShareFileFn,
  );

  Future<void> _togglePlayImpl(
    CraftEntryModel entry, {
    CraftVariant? variant,
    double speed = 1.0,
  }) async {
    if (!_state.canPlayCard) return;
    focusEntry(entry.id);
    await _playbackCoordinator.togglePlay(
      entry,
      variant: variant,
      speed: speed,
      selectedVoiceId: _state.selectedVoiceId,
      defaultVoiceId: _state.activeVoice?.id,
    );
  }

  Future<void> _playFromOffsetImpl(
    CraftEntryModel entry,
    Duration offset, {
    CraftVariant? variant,
    double speed = 1.0,
  }) async {
    if (!_state.canPlayCard) return;
    focusEntry(entry.id);
    await _playbackCoordinator.playFromOffset(
      entry,
      offset,
      variant: variant,
      speed: speed,
      selectedVoiceId: _state.selectedVoiceId,
      defaultVoiceId: _state.activeVoice?.id,
    );
  }

  Future<String?> _saveEntryToLibraryImpl(CraftEntryModel entry) =>
      _exportService.saveEntryToLibrary(
        entry,
        selectedVoiceId: _state.selectedVoiceId,
        defaultVoiceId: _state.activeVoice?.id,
      );

  Future<FileShareOutcome> _exportEntryAudioImpl(CraftEntryModel entry) =>
      _exportService.exportEntryAudio(
        entry,
        selectedVoiceId: _state.selectedVoiceId,
        defaultVoiceId: _state.activeVoice?.id,
      );

  Future<void> _switchVariantImpl(
    CraftEntryModel entry,
    CraftVariant variant, {
    double? speed,
  }) async {
    focusEntry(entry.id);
    final originatingUserId = _currentUserId();
    final currentSession = _sessionEnv.guard(originatingUserId);
    await _playbackCoordinator.switchVariant(
      entry,
      variant,
      speed: speed,
      selectedVoiceId: _state.selectedVoiceId,
      defaultVoiceId: _state.activeVoice?.id,
    );
    if (!currentSession()) return;
    final current = _knownEntries[entry.id] ?? entry;
    _knownEntries = {
      ..._knownEntries,
      entry.id: current.copyWith(activeVariant: variant),
    };
  }

  Future<void> _withFocusedEntry(
    Future<void> Function(CraftEntryModel entry) action,
  ) async {
    final entryId = _state.effectiveFocusedEntryId;
    if (entryId == null) return;
    final entry = await resolveEntry(entryId);
    if (entry == null || !_ref.mounted) return;
    await action(entry);
  }

  Future<void> _toggleFocusedPlayImpl() => _withFocusedEntry(
    (entry) => togglePlay(entry, speed: _audio.continuationSpeed(entry.id)),
  );

  Future<void> _toggleFocusedMiniEchoImpl() =>
      _withFocusedEntry(toggleMiniEcho);

  Future<void> _toggleMiniEchoImpl(CraftEntryModel entry) async {
    if (!_state.canToggleEcho(entry.id)) return;
    if (_state.startingEchoEntryId == entry.id) {
      await cancelMiniEcho(entry.id);
    } else if (_state.recordingEchoEntryId == entry.id) {
      await stopMiniEchoAndAssess(entry);
    } else {
      await startMiniEcho(entry);
    }
  }

  Future<void> _toggleFocusedTakePlaybackImpl() =>
      _withFocusedEntry(toggleTakePlayback);

  Future<bool> _saveHighlightChunkImpl(
    CraftEntryModel entry,
    CraftHighlight highlight,
  ) async {
    focusEntry(entry.id);
    final nativeLang =
        _ref.read(appPreferencesCtrlProvider).value?.effectiveNativeLanguage ??
        'en';
    try {
      await _ref
          .read(vocabularyRepositoryProvider)
          .addWord(
            word: highlight.phrase,
            language: canonicalMediaLanguageTag(nativeLang),
            targetLanguage: canonicalMediaLanguageTag(entry.targetLanguage),
          );
      return true;
    } on Object catch (e, st) {
      _log.warning('saveHighlightChunk failed: $e', e, st);
      return false;
    }
  }

  Future<bool> _updateSourceAndReRewriteImpl(
    CraftEntryModel entry,
    String newSourceText, {
    String? contextNote,
    bool includeContextNote = false,
  }) async {
    final normalized = normalizeCraftText(newSourceText);
    if (!meetsCraftMinTextLength(normalized)) return false;
    final originatingUserId = _currentUserId();
    final currentSession = _sessionEnv.guard(originatingUserId);
    if (originatingUserId == null) return false;
    try {
      final payload = <String, dynamic>{
        'sourceText': normalized,
        'reRewrite': true,
        if (includeContextNote) 'contextNote': contextNote?.trim() ?? '',
      };
      final json = await _ref
          .read(craftEntriesApiProvider)
          .update(entry.id, payload);
      if (!currentSession()) return false;
      final refreshed = CraftEntryModel.fromWireJson(json);
      await _ref
          .read(appDatabaseProvider)
          .craftEntryDao
          .updateRow(refreshed.toRow(serverUpdatedAt: refreshed.updatedAt));
      if (!currentSession()) return false;
      _knownEntries = {..._knownEntries, refreshed.id: refreshed};
      focusEntry(refreshed.id);
      if (_state.playingTakeEntryId == refreshed.id) {
        await stopTakePlayback();
        if (!currentSession()) {
          return false;
        }
      }
      unawaited(
        _miniEchoService.takes.deleteRetainedTake(
          entry,
          feedbackTakePath: _state.echoFeedbackByEntry[entry.id]?.takePath,
        ),
      );
      if (!currentSession()) return false;
      _setState(
        _state.copyWith(
          echoFeedbackByEntry: {..._state.echoFeedbackByEntry}
            ..remove(refreshed.id),
        ),
      );
      unawaited(
        _playbackCoordinator.playEntryAudioAndAlign(
          refreshed,
          speed: 1.0,
          selectedVoiceId: _state.selectedVoiceId,
          defaultVoiceId: _state.activeVoice?.id,
        ),
      );
      return true;
    } on Object catch (e, st) {
      _log.warning('updateSourceAndReRewrite failed: $e', e, st);
      if (currentSession()) {
        _setState(_state.copyWith(failure: mapCraftFailure(e, isVoice: false)));
      }
      return false;
    }
  }

  Future<void> _softDeleteEntryImpl(CraftEntryModel entry) async {
    await _audio.stopEntry(entry.id, cancelMiniEcho);
    final takePathToDelete =
        entry.lastTakePath ??
        _state.echoFeedbackByEntry[entry.id]?.takePath ??
        _miniEcho?.takes.liveTakePathFor(entry.id) ??
        _knownEntries[entry.id]?.lastTakePath;
    _miniEchoService.takes.recordPendingDelete(
      entry.id,
      userId: _currentUserId(),
      takePath: takePathToDelete,
    );
    _knownEntries = {..._knownEntries}..remove(entry.id);
    if (_ref.mounted) {
      _setState(
        _state.copyWith(
          echoFeedbackByEntry: {..._state.echoFeedbackByEntry}
            ..remove(entry.id),
          clearFocusedEntryId: _state.focusedEntryId == entry.id,
        ),
      );
    }
    await _tombstoneCoordinator.softDelete(entry.id);
  }

  Future<void> _startDailyEchoImpl() async {
    final todayRows = await _ref
        .read(appDatabaseProvider)
        .craftEntryDao
        .listTodayActiveEntries();
    if (!_ref.mounted || todayRows.isEmpty) return;
    final entries = todayRows.map(CraftEntryModel.fromRow).toList();
    _setState(
      _state.copyWith(
        dailyEchoIds: entries.map((e) => e.id).toList(growable: false),
        dailyEchoIndex: 0,
        focusedEntryId: entries.first.id,
      ),
    );
    await _playbackCoordinator.playEntryAudioAndAlign(
      entries.first,
      speed: 1.0,
      selectedVoiceId: _state.selectedVoiceId,
      defaultVoiceId: _state.activeVoice?.id,
    );
  }

  Future<void> _nextDailyEchoImpl(List<CraftEntryModel> visibleEntries) async {
    if (!_state.isDailyEchoActive) return;
    final next = _state.dailyEchoIndex + 1;
    if (next >= _state.dailyEchoIds.length) {
      stopDailyEcho();
      return;
    }
    _setState(_state.copyWith(dailyEchoIndex: next));
    final nextId = _state.dailyEchoIds[next];
    focusEntry(nextId);
    for (final entry in visibleEntries) {
      if (entry.id == nextId) {
        await _playbackCoordinator.playEntryAudioAndAlign(
          entry,
          speed: 1.0,
          selectedVoiceId: _state.selectedVoiceId,
          defaultVoiceId: _state.activeVoice?.id,
        );
        return;
      }
    }
  }
}
