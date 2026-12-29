part of 'craft_entries_controller.dart';

extension _CraftEntriesSubmit on CraftEntriesController {
  Future<String?> _submitTextImpl(String rawText) async {
    final normalized = normalizeCraftText(rawText);
    if (!meetsCraftMinTextLength(normalized)) return null;

    final userId = _currentUserId();
    if (userId == null) {
      _setState(_state.copyWith(failure: const CraftSignInRequiredFailure()));
      return null;
    }

    if (_state.reviewBeforeCraft || isCraftLongText(normalized)) {
      await _prepareDraftImpl(text: normalized, inputKind: CraftInputKind.text);
      return null;
    }

    final nativeLang = _ref
        .read(appPreferencesCtrlProvider)
        .valueOrNull
        ?.effectiveNativeLanguage;
    await _sseRunner.run(
      inputKind: CraftInputKind.text,
      initialSourceText: normalized,
      targetLanguage: _state.targetLanguage,
      originatingUserId: userId,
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

  Future<void> _submitVoiceStream(
    String audioPath,
    String originatingUserId, {
    int? voiceDurationMs,
    bool limitReached = false,
  }) async {
    _lastVoiceLimitReached = limitReached;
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
    final currentSession = _sessionEnv.guard(ownerId);
    await _ref
        .read(appDatabaseProvider)
        .craftEntryDao
        .insertRow(entry.toRow(serverUpdatedAt: entry.updatedAt));
    if (!currentSession()) return;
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
        speed: kCraftNormalSpeed,
        selectedVoiceId: _state.selectedVoiceId,
        defaultVoiceId: _state.activeVoice?.id,
      ),
    );
  }
}
