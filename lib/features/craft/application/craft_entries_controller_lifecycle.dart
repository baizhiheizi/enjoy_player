part of 'craft_entries_controller.dart';

extension _CraftEntriesLifecycle on CraftEntriesController {
  void _handleAuthUpdate(AuthState? nextAuth) {
    final nextUserId = nextAuth is AuthSignedIn ? nextAuth.profile.id : null;
    if (nextUserId != _lastAuthUserId) {
      _lastAuthUserId = nextUserId;
      _voicesLoaded = false;
      _voiceCaptureCoordinator.handleAccountSwitch();
      unawaited(_sseRunner.cancel());
      if (nextUserId == null) {
        _knownEntries = const {};
      }
      _setState(
        _state.copyWith(
          echoFeedbackByEntry: const {},
          isRoutingLongText: false,
          clearStreamingEntry: true,
          clearStreamingStatus: true,
          clearFocusedEntryId: nextUserId == null,
        ),
      );
      unawaited(stopAllPlayback());
      if (_state.isCapturing ||
          _state.isStartingCapture ||
          _voiceCaptureCoordinator.hasCappedOrInFlightStop) {
        unawaited(cancelCapture());
      }
      final activeEchoId =
          _state.recordingEchoEntryId ?? _state.startingEchoEntryId;
      if (activeEchoId != null) {
        unawaited(cancelMiniEcho(activeEchoId));
      }
    }
    if (nextUserId != null) {
      unawaited(_takeStore.sweepOrphanedTakes());
      if (!_voicesLoaded) {
        unawaited(loadVoices());
      }
    }
  }

  Future<void> _recoverPendingTombstones(String userId, AppDatabase db) async {
    final pending = await db.craftEntryDao.listPendingTombstones();
    for (final row in pending) {
      if (_tombstoneCoordinator.hasPendingTimer(row.id)) continue;
      if (!_ref.mounted || _currentUserId() != userId) return;
      _takeStore.clearPendingDelete(row.id);
      final takePath = row.lastTakePath;
      if (takePath != null && takePath.isNotEmpty) {
        await deleteFileIfExists(takePath, log: _log);
        await db.craftEntryDao.clearRetainedTake(row.id);
      }
      if (row.syncStatus == 'pending' &&
          _ref.mounted &&
          _currentUserId() == userId) {
        await _ref.read(syncEnqueueProvider)(
          SyncEntityType.craftEntry,
          row.id,
          SyncAction.delete,
        );
      }
    }
  }

  Future<CraftEntryModel?> _resolveEntryImpl(String entryId) async {
    final cached = _knownEntries[entryId];
    if (cached != null) return cached;
    final row = await _ref
        .read(appDatabaseProvider)
        .craftEntryDao
        .getById(entryId);
    if (row == null || row.deletedAt != null) return null;
    final model = CraftEntryModel.fromRow(row);
    _knownEntries = {..._knownEntries, entryId: model};
    return model;
  }

  bool _hasTakeForImpl(String entryId) {
    final live = _state.echoFeedbackByEntry[entryId]?.takePath;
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
      ),
    );
    unawaited(_takeStore.sweepOrphanedTakes());
    await loadVoices();
  }

  Future<void> _toggleShowIpaImpl() async {
    final next = !_state.showIpa;
    _setState(_state.copyWith(showIpa: next));
    await _ref.read(craftPreferencesCtrlProvider.notifier).setShowIpa(next);
  }

  Future<void> _loadVoicesImpl({bool force = false}) async {
    if (_voicesLoaded && !force) return;
    final auth = _ref.read(authCtrlProvider).valueOrNull;
    if (auth is! AuthSignedIn) return;
    _voicesLoaded = true;
    try {
      final catalog = await _ref
          .read(craftAiApiProvider)
          .fetchVoices(targetLanguage: _state.targetLanguage);
      if (!_ref.mounted || catalog.voices.isEmpty) return;
      final currentVoice = _state.selectedVoiceId;
      final hasCurrent =
          currentVoice != null &&
          catalog.voices.any((v) => v.id == currentVoice);
      _setState(
        _state.copyWith(
          voices: catalog.voices,
          proUnlocked: catalog.proUnlocked,
          targetLanguage: catalog.canonicalLocale ?? _state.targetLanguage,
          selectedVoiceId: hasCurrent
              ? currentVoice
              : (catalog.defaultVoice ?? catalog.voices.first.id),
        ),
      );
    } on Object catch (e, st) {
      _log.fine('fetchVoices skipped/failed: $e', e, st);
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
