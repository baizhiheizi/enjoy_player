part of 'craft_entries_controller.dart';

extension _CraftEntriesLifecycle on CraftEntriesController {
  Future<void> _disposeResourcesImpl() async {
    _draftGeneration++;
    _publishCapturing(false);
    Future<void> guard(String name, FutureOr<void> Function() action) async {
      try {
        await action();
      } on Object catch (e, st) {
        _log.warning('dispose $name failed', e, st);
      }
    }

    await guard('longAudio', () => _longAudio?.dispose());
    await guard('miniEcho', () => _miniEcho?.dispose());
    await guard('streamRunner', () => _streamRunner?.cancel());
    await guard('capture', () => _capture?.dispose());
    await guard('playback', () => _playback?.dispose());
    await guard('tombstones', () {
      _tombstones?.dispose();
      _tombstones = null;
    });
  }

  CraftMiniEchoService _createMiniEchoService() {
    final takes = CraftMiniEchoTakeStore(
      env: _sessionEnv,
      readKnownEntry: (id) => _knownEntries[id],
      hasPendingTombstoneTimer: (id) =>
          _tombstoneCoordinator.hasPendingTimer(id),
      recoverPendingTombstones: _recoverPendingTombstones,
    );
    final preview = CraftMiniEchoTakePreview(
      env: _sessionEnv,
      readPreviewPlayer: () => _ref.read(recordingPreviewPlayerProvider),
      beforePreview: _audio.beforePreview,
      focusEntry: focusEntry,
      takePathFor: takes.takePathFor,
    );
    return CraftMiniEchoService(
      env: _sessionEnv,
      takes: takes,
      preview: preview,
      readAssessmentService: () => _ref.read(assessmentServiceProvider),
      focusEntry: focusEntry,
      updateKnownEntry: (entry) =>
          _knownEntries = {..._knownEntries, entry.id: entry},
      isCaptureBusy: () => _capture?.isBusy ?? false,
    );
  }

  void _handleAuthUpdate(String? nextUserId) {
    _draftGeneration++;
    _voicesLoaded = false;
    _capture?.handleAccountSwitch();
    _longAudio?.handleAccountSwitch();
    _miniEcho?.takes.clearLiveTakes();
    _playback?.handleAccountSwitch();
    unawaited(_streamRunner?.cancel());
    _knownEntries = const {};
    _setState(
      _state.copyWith(
        echoFeedbackByEntry: const {},
        isLoadingVoices: false,
        isVoicePaused: false,
        isPreparingDraft: false,
        hasPendingLongAudio: false,
        clearLongTextPhase: true,
        clearLongAudioPhase: true,
        clearDraftReview: true,
        clearLongPassageAction: true,
        clearStreamingEntry: true,
        clearStreamingStatus: true,
        clearFocusedEntryId: true,
      ),
    );
    unawaited(stopAllPlayback());
    if (nextUserId != null) unawaited(loadVoices());
  }

  Future<void> _recoverPendingTombstones(String userId, AppDatabase db) async {
    final currentSession = _sessionEnv.guard(userId);
    final pending = await db.craftEntryDao.listPendingTombstones();
    for (final row in pending) {
      if (_tombstoneCoordinator.hasPendingTimer(row.id)) continue;
      if (!currentSession()) return;
      _miniEchoService.takes.clearPendingDelete(row.id);
      final takePath = row.lastTakePath;
      if (takePath != null && takePath.isNotEmpty) {
        await deleteFileIfExists(takePath, log: _log);
        await db.craftEntryDao.clearRetainedTake(row.id);
      }
      if (row.syncStatus == 'pending' && currentSession()) {
        await _ref.read(syncEnqueueProvider)(
          SyncEntityType.craftEntry,
          row.id,
          SyncAction.delete,
        );
      }
    }
  }

  Future<CraftEntryModel?> _resolveEntryImpl(String entryId) async {
    final currentSession = _sessionEnv.guard(_currentUserId());
    final cached = _knownEntries[entryId];
    if (cached != null) return cached;
    final row = await _ref
        .read(appDatabaseProvider)
        .craftEntryDao
        .getById(entryId);
    if (!currentSession() || row == null || row.deletedAt != null) return null;
    final model = CraftEntryModel.fromRow(row);
    _knownEntries = {..._knownEntries, entryId: model};
    return model;
  }

  bool _hasTakeForImpl(String entryId) {
    final live =
        _state.echoFeedbackByEntry[entryId]?.takePath ??
        _miniEcho?.takes.liveTakePathFor(entryId);
    if (live != null && live.isNotEmpty) return true;
    final stored = _knownEntries[entryId]?.lastTakePath;
    return stored != null && stored.isNotEmpty;
  }

  bool _hasViewableAssessmentForImpl(String entryId) {
    final entry = _knownEntries[entryId];
    if (entry == null) return false;
    if (miniEchoFeedbackFor(_state, entry)?.detail != null) return true;
    if (!hasTakeFor(entryId)) return false;
    final storedVariant = entry.lastAssessmentVariant;
    return storedVariant == null || storedVariant == entry.activeVariant;
  }

  Future<void> _hydrateAndLoadVoices() async {
    if (!_ref.mounted) return;
    final prefs = await _ref.read(craftPreferencesCtrlProvider.notifier).load();
    if (!_ref.mounted) return;
    final base = craftBaseLanguage(_state.targetLanguage);
    final savedVoice = prefs.voices[base];
    _setState(
      _state.copyWith(
        selectedVoiceId: (savedVoice != null && _state.selectedVoiceId == null)
            ? savedVoice
            : null,
        showIpa: prefs.showIpa,
        reviewBeforeCraft: prefs.reviewBeforeCraft,
      ),
    );
    unawaited(_miniEchoService.takes.sweepOrphanedTakes());
    await loadVoices();
  }

  Future<void> _toggleShowIpaImpl() async {
    final next = !_state.showIpa;
    _setState(_state.copyWith(showIpa: next));
    await _ref.read(craftPreferencesCtrlProvider.notifier).setShowIpa(next);
  }

  Future<void> _loadVoicesImpl({bool force = false}) async {
    if (_voicesLoaded && !force) return;
    final userId = _currentUserId();
    if (userId == null) return;
    final currentSession = _sessionEnv.guard(userId);
    final requestedLanguage = _state.targetLanguage;
    _voicesLoaded = true;
    _setState(_state.copyWith(isLoadingVoices: true));
    try {
      final catalog = await _ref
          .read(craftAiApiProvider)
          .fetchVoices(targetLanguage: requestedLanguage);
      if (!currentSession() || _state.targetLanguage != requestedLanguage) {
        return;
      }
      if (catalog.voices.isEmpty) {
        _setState(_state.copyWith(isLoadingVoices: false));
        return;
      }
      final currentVoice = _state.selectedVoiceId;
      final hasCurrent =
          currentVoice != null &&
          catalog.voices.any((v) => v.id == currentVoice);
      _setState(
        _state.copyWith(
          voices: catalog.voices,
          isLoadingVoices: false,
          proUnlocked: catalog.proUnlocked,
          capabilities: catalog.capabilities,
          targetLanguage: catalog.canonicalLocale ?? _state.targetLanguage,
          selectedVoiceId: hasCurrent
              ? currentVoice
              : (catalog.defaultVoice ?? catalog.voices.first.id),
        ),
      );
    } on Object catch (e, st) {
      _log.fine('fetchVoices skipped/failed: $e', e, st);
      if (currentSession() && _state.targetLanguage == requestedLanguage) {
        _setState(_state.copyWith(isLoadingVoices: false));
      }
    }
  }

  void _setTargetLanguageImpl(String locale) {
    final canonical = canonicalCraftTargetLocale(locale);
    if (canonical == _state.targetLanguage) return;
    _voicesLoaded = false;
    _setState(
      _state.copyWith(
        targetLanguage: canonical,
        clearSelectedVoice: true,
        clearFailure: true,
      ),
    );
    unawaited(loadVoices(force: true));
  }

  void _setSelectedVoiceImpl(String voiceId) {
    _setState(_state.copyWith(selectedVoiceId: voiceId, clearFailure: true));
    unawaited(
      _ref
          .read(craftPreferencesCtrlProvider.notifier)
          .setVoice(craftBaseLanguage(_state.targetLanguage), voiceId),
    );
  }
}
