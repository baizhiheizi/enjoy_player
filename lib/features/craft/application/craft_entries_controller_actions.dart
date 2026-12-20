part of 'craft_entries_controller.dart';

extension _CraftEntriesActions on CraftEntriesController {
  Future<String?> _submitTextImpl(String rawText) async {
    final normalized = normalizeCraftText(rawText);
    if (!meetsCraftMinTextLength(normalized)) return null;

    final auth = _ref.read(authCtrlProvider).valueOrNull;
    if (auth is! AuthSignedIn) {
      _setState(_state.copyWith(failure: const CraftSignInRequiredFailure()));
      return null;
    }

    if (isCraftLongText(normalized)) {
      return _routeLongTextToLibrary(normalized, auth.profile.id);
    }

    final nativeLang = _ref
        .read(appPreferencesCtrlProvider)
        .valueOrNull
        ?.effectiveNativeLanguage;
    await _sseRunner.run(
      inputKind: CraftInputKind.text,
      initialSourceText: normalized,
      targetLanguage: _state.targetLanguage,
      originatingUserId: auth.profile.id,
      streamFactory: () => _ref
          .read(craftAiApiProvider)
          .streamCraftText(
            text: normalized,
            targetLanguage: _state.targetLanguage,
            nativeLanguage: nativeLang,
            voice: _state.selectedVoiceId,
          ),
    );
    return null;
  }

  Future<String?> _routeLongTextToLibrary(String text, String userId) async {
    _setState(_state.copyWith(isRoutingLongText: true, clearFailure: true));
    try {
      final truncated = text.length > craftMaxTextLength
          ? text.substring(0, craftMaxTextLength)
          : text;
      final synth = await _ref
          .read(craftSynthesizerProvider)
          .synthesize(
            text: truncated,
            language: _state.targetLanguage,
            voice: _state.selectedVoiceId,
          );
      if (!_ref.mounted || _currentUserId() != userId) return null;
      final timelineJson030 = await buildCraftPrimaryTimelineJsonGated(
        synth.wordBoundaries,
        language: _state.targetLanguage,
      );
      if (!_ref.mounted || _currentUserId() != userId) return null;
      final enriched = await _ref
          .read(craftTimelineEnricherProvider)
          .enrich(
            timelineJson: timelineJson030,
            audioBytes: synth.audioBytes,
            language: _state.targetLanguage,
          );
      if (!_ref.mounted || _currentUserId() != userId) return null;
      final mediaId = await _ref
          .read(craftLibraryRepositoryProvider)
          .importCraftedFromText(
            audioBytes: synth.audioBytes,
            audioFormat: synth.format,
            learningLanguage: _state.targetLanguage,
            text: truncated,
            normalizedText: truncated,
            primaryTimelineJson: enriched,
            voice: _state.selectedVoiceId,
            sourceFlag: 'craft-direct',
            signedInUserId: userId,
          );
      if (!_ref.mounted || _currentUserId() != userId) return null;
      _setState(_state.copyWith(isRoutingLongText: false));
      return mediaId;
    } on Object catch (e, st) {
      _log.warning('long-text library route failed: $e', e, st);
      if (_ref.mounted && _currentUserId() == userId) {
        _setState(
          _state.copyWith(
            isRoutingLongText: false,
            failure: mapCraftFailure(e, isVoice: false),
          ),
        );
      }
      return null;
    }
  }

  Future<void> _submitVoiceStream(
    String audioPath,
    String originatingUserId,
  ) async {
    final nativeLang = _ref
        .read(appPreferencesCtrlProvider)
        .valueOrNull
        ?.effectiveNativeLanguage;
    await _sseRunner.run(
      inputKind: CraftInputKind.voice,
      initialSourceText: '...',
      targetLanguage: _state.targetLanguage,
      originatingUserId: originatingUserId,
      streamFactory: () => _ref
          .read(craftAiApiProvider)
          .streamCraftVoice(
            audioFilePath: audioPath,
            audioFilename: p.basename(audioPath),
            targetLanguage: _state.targetLanguage,
            nativeLanguage: nativeLang,
            voice: _state.selectedVoiceId,
          ),
    );
  }

  Future<void> _persistStreamDone(CraftEntryModel entry, String ownerId) async {
    await _ref
        .read(appDatabaseProvider)
        .craftEntryDao
        .insertRow(entry.toRow(serverUpdatedAt: entry.updatedAt));
    if (!_ref.mounted || _currentUserId() != ownerId) return;
    _knownEntries = {..._knownEntries, entry.id: entry};
    _setState(
      _state.copyWith(
        clearStreamingEntry: true,
        clearStreamingStatus: true,
        focusedEntryId: entry.id,
      ),
    );
    unawaited(
      _playbackCoordinator.playEntryAudioAndAlign(
        entry,
        speed: 1.0,
        selectedVoiceId: _state.selectedVoiceId,
        defaultVoiceId: _state.activeVoice?.id,
      ),
    );
  }

  Future<void> _togglePlayImpl(
    CraftEntryModel entry, {
    CraftVariant? variant,
    double speed = 1.0,
  }) async {
    focusEntry(entry.id);
    await stopTakePlayback();
    await _playbackCoordinator.togglePlay(
      entry,
      variant: variant,
      speed: speed,
      selectedVoiceId: _state.selectedVoiceId,
      defaultVoiceId: _state.activeVoice?.id,
    );
  }

  Future<void> _switchVariantImpl(
    CraftEntryModel entry,
    CraftVariant variant,
  ) async {
    focusEntry(entry.id);
    final originatingUserId = _currentUserId();
    await _playbackCoordinator.switchVariant(
      entry,
      variant,
      selectedVoiceId: _state.selectedVoiceId,
      defaultVoiceId: _state.activeVoice?.id,
    );
    if (!_ref.mounted || _currentUserId() != originatingUserId) return;
    final current = _knownEntries[entry.id] ?? entry;
    _knownEntries = {
      ..._knownEntries,
      entry.id: current.copyWith(activeVariant: variant),
    };
  }

  Future<void> _toggleFocusedPlayImpl() async {
    final entryId = _state.effectiveFocusedEntryId;
    if (entryId == null) return;
    final entry = await resolveEntry(entryId);
    if (entry == null || !_ref.mounted) return;
    final speed =
        (entry.id == _state.playingEntryId ||
            entry.id == _playback?.pausedEntryId)
        ? _state.playingSpeed
        : 1.0;
    await togglePlay(entry, speed: speed);
  }

  Future<void> _toggleFocusedMiniEchoImpl() async {
    final entryId = _state.effectiveFocusedEntryId;
    if (entryId == null) return;
    final entry = await resolveEntry(entryId);
    if (entry == null || !_ref.mounted) return;
    if (_state.startingEchoEntryId == entry.id) {
      await cancelMiniEcho(entry.id);
      return;
    }
    if (_state.recordingEchoEntryId == entry.id) {
      await stopMiniEchoAndAssess(entry);
      return;
    }
    await startMiniEcho(entry);
  }

  Future<void> _toggleFocusedTakePlaybackImpl() async {
    final entryId = _state.effectiveFocusedEntryId;
    if (entryId == null) return;
    final entry = await resolveEntry(entryId);
    if (entry == null || !_ref.mounted) return;
    await toggleTakePlayback(entry);
  }

  Future<bool> _saveHighlightChunkImpl(
    CraftEntryModel entry,
    CraftHighlight highlight,
  ) async {
    focusEntry(entry.id);
    final nativeLang =
        _ref
            .read(appPreferencesCtrlProvider)
            .valueOrNull
            ?.effectiveNativeLanguage ??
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
    String newSourceText,
  ) async {
    final normalized = normalizeCraftText(newSourceText);
    if (!meetsCraftMinTextLength(normalized)) return false;
    final originatingUserId = _currentUserId();
    if (originatingUserId == null) return false;
    try {
      final json = await _ref.read(craftEntriesApiProvider).update(entry.id, {
        'sourceText': normalized,
        'reRewrite': true,
      });
      if (!_ref.mounted || _currentUserId() != originatingUserId) return false;
      final refreshed = CraftEntryModel.fromWireJson(json);
      await _ref
          .read(appDatabaseProvider)
          .craftEntryDao
          .updateRow(refreshed.toRow(serverUpdatedAt: refreshed.updatedAt));
      if (!_ref.mounted || _currentUserId() != originatingUserId) return false;
      _knownEntries = {..._knownEntries, refreshed.id: refreshed};
      focusEntry(refreshed.id);
      if (_state.playingTakeEntryId == refreshed.id) {
        await stopTakePlayback();
        if (!_ref.mounted || _currentUserId() != originatingUserId) {
          return false;
        }
      }
      unawaited(
        _miniEchoService.deleteRetainedTake(
          entry,
          feedbackTakePath: _state.echoFeedbackByEntry[entry.id]?.takePath,
        ),
      );
      if (!_ref.mounted || _currentUserId() != originatingUserId) return false;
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
      if (_ref.mounted && _currentUserId() == originatingUserId) {
        _setState(_state.copyWith(failure: mapCraftFailure(e, isVoice: false)));
      }
      return false;
    }
  }

  Future<void> _softDeleteEntryImpl(CraftEntryModel entry) async {
    if (_state.playingEntryId == entry.id ||
        _playback?.pausedEntryId == entry.id) {
      await stopPlayback();
    }
    if (_state.playingTakeEntryId == entry.id) {
      await stopTakePlayback();
    }
    if (_state.recordingEchoEntryId == entry.id ||
        _state.startingEchoEntryId == entry.id) {
      await cancelMiniEcho(entry.id);
    }
    final takePathToDelete =
        entry.lastTakePath ??
        _state.echoFeedbackByEntry[entry.id]?.takePath ??
        _miniEcho?.liveTakePathFor(entry.id) ??
        _knownEntries[entry.id]?.lastTakePath;
    _miniEchoService.recordPendingDelete(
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
    await stopTakePlayback();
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
        await stopTakePlayback();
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
