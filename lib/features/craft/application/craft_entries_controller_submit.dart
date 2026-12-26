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

    if (isCraftLongText(normalized)) {
      return _routeLongTextToLibrary(normalized, userId);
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

  Future<String?> _routeLongTextToLibrary(String text, String userId) async {
    final currentSession = _sessionEnv.guard(userId);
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
      if (!currentSession()) return null;
      final timelineJson030 = await buildCraftPrimaryTimelineJsonGated(
        synth.wordBoundaries,
        language: _state.targetLanguage,
      );
      if (!currentSession()) return null;
      final enriched = await _ref
          .read(craftTimelineEnricherProvider)
          .enrich(
            timelineJson: timelineJson030,
            audioBytes: synth.audioBytes,
            language: _state.targetLanguage,
          );
      if (!currentSession()) return null;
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
      if (!currentSession()) return null;
      _setState(_state.copyWith(isRoutingLongText: false));
      return mediaId;
    } on Object catch (e, st) {
      _log.warning('long-text library route failed: $e', e, st);
      if (currentSession()) {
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
