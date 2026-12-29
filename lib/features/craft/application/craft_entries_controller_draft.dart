part of 'craft_entries_controller.dart';

const int kCraftAutoReviewDurationMs = 45000;

extension _CraftEntriesDraft on CraftEntriesController {
  CraftLongAudioService _createLongAudioService() => CraftLongAudioService(
    env: _sessionEnv,
    readAsrApi: () => _ref.read(asrApiProvider),
    readUploadApi: () => _ref.read(asrMediaUploadApiProvider),
  );

  Future<void> _toggleReviewBeforeCraftImpl() async {
    final next = !_state.reviewBeforeCraft;
    _setState(_state.copyWith(reviewBeforeCraft: next));
    await _ref
        .read(craftPreferencesCtrlProvider.notifier)
        .setReviewBeforeCraft(next);
  }

  Future<bool> _handleCapturedVoiceImpl(CraftCapturedVoiceClip clip) async {
    final thresholdMs = _state.capabilities.asyncAsrThresholdSeconds * 1000;
    if (clip.durationMs > thresholdMs ||
        clip.byteLength > _state.capabilities.maxSyncAudioBytes) {
      return _longAudioService.run(clip, onTranscribed: _onLongAudioDone);
    }
    if (clip.durationMs > kCraftAutoReviewDurationMs ||
        _state.reviewBeforeCraft) {
      await _prepareDraftImpl(
        audioPath: clip.path,
        inputKind: CraftInputKind.voice,
        ownerId: clip.originatingUserId,
        voiceDurationMs: clip.durationMs,
        limitReached: clip.limitReached,
      );
      return false;
    }
    await _submitVoiceStream(
      clip.path,
      clip.originatingUserId,
      voiceDurationMs: clip.durationMs,
      limitReached: clip.limitReached,
    );
    return false;
  }

  Future<bool> _onLongAudioDone({
    required String text,
    required String? detectedLanguage,
    required int durationMs,
    required bool limitReached,
    required String ownerId,
  }) => _prepareDraftImpl(
    text: text,
    sourceLanguage: detectedLanguage,
    inputKind: CraftInputKind.voice,
    ownerId: ownerId,
    voiceDurationMs: durationMs,
    limitReached: limitReached,
  );

  Future<void> _retryPendingLongAudioImpl() =>
      _longAudioService.retry(onTranscribed: _onLongAudioDone);

  Future<void> _discardPendingLongAudioImpl() => _longAudioService.discard();

  Future<bool> _prepareDraftImpl({
    String? text,
    String? audioPath,
    String? sourceLanguage,
    required CraftInputKind inputKind,
    String? ownerId,
    int? voiceDurationMs,
    bool limitReached = false,
  }) async {
    final userId = ownerId ?? _currentUserId();
    if (userId == null) {
      _setState(_state.copyWith(failure: const CraftSignInRequiredFailure()));
      return false;
    }
    final generation = ++_draftGeneration;
    final currentSession = _sessionEnv.guard(userId);
    final nativeLang = _ref
        .read(appPreferencesCtrlProvider)
        .valueOrNull
        ?.effectiveNativeLanguage;
    _setState(_state.copyWith(isPreparingDraft: true, clearFailure: true));
    try {
      final draft = await _ref
          .read(craftAiApiProvider)
          .prepareDraft(
            text: text,
            audioFilePath: audioPath,
            audioFilename: audioPath == null
                ? 'voice.wav'
                : p.basename(audioPath),
            targetLanguage: _state.targetLanguage,
            nativeLanguage: nativeLang,
            sourceLanguage: sourceLanguage,
            voice: _state.selectedVoiceId,
          );
      if (!currentSession() || generation != _draftGeneration) return false;
      _setState(
        _state.copyWith(
          isPreparingDraft: false,
          draftReview: CraftDraftReviewState(
            draft: draft,
            inputKind: inputKind,
            voiceDurationMs: voiceDurationMs ?? draft.durationMs,
            limitReached: limitReached,
          ),
        ),
      );
      return true;
    } on Object catch (e, st) {
      _log.warning('prepareDraft failed: $e', e, st);
      if (currentSession() && generation == _draftGeneration) {
        _setState(
          _state.copyWith(
            isPreparingDraft: false,
            failure: mapCraftFailure(e, isVoice: audioPath != null),
          ),
        );
      }
      return false;
    }
  }

  void _dismissDraftReviewImpl() {
    if (_state.longPassageAction != null) return;
    _setState(
      _state.copyWith(
        clearDraftReview: true,
        clearFailure: _state.draftReview != null,
      ),
    );
  }

  Future<void> _confirmDraftAsCardImpl(
    CraftDraftReviewSubmitPayload payload,
  ) async {
    final current = _state.draftReview;
    if (current == null) return;
    final userId = _currentUserId();
    if (userId == null) {
      _setState(_state.copyWith(failure: const CraftSignInRequiredFailure()));
      return;
    }
    final normalized = normalizeCraftText(payload.editedText);
    if (!meetsCraftMinTextLength(normalized)) return;
    final nativeLang = _ref
        .read(appPreferencesCtrlProvider)
        .valueOrNull
        ?.effectiveNativeLanguage;
    _setState(_state.copyWith(clearDraftReview: true, clearFailure: true));
    await _sseRunner.run(
      inputKind: current.inputKind,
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
            rawSourceText: payload.rawText,
            contextNote: payload.contextNote,
          ),
    );
  }

  Future<String?> _confirmDraftToLibraryImpl(
    CraftDraftReviewSubmitPayload payload,
  ) async {
    final current = _state.draftReview;
    if (current == null) return null;
    final userId = _currentUserId();
    if (userId == null) {
      _setState(_state.copyWith(failure: const CraftSignInRequiredFailure()));
      return null;
    }
    final trimmed = payload.editedText.trim();
    if (!meetsCraftMinTextLength(trimmed) ||
        trimmed.length > craftMaxLongPassageChars) {
      return null;
    }
    final generation = ++_draftGeneration;
    final currentSession = _sessionEnv.guard(userId);
    final nativeLang = _ref
        .read(appPreferencesCtrlProvider)
        .valueOrNull
        ?.effectiveNativeLanguage;
    final detected = current.draft.detectedLanguage?.trim();
    final sourceLanguage = (detected != null && detected.isNotEmpty)
        ? craftBaseLanguage(detected)
        : null;
    _setState(
      _state.copyWith(
        longPassageAction: CraftLongPassageAction.libraryScript,
        longTextPhase: CraftLongTextPhase.translating,
        clearFailure: true,
      ),
    );
    try {
      final result = await _ref
          .read(craftAiApiProvider)
          .runLongPassage(
            text: trimmed,
            targetLanguage: _state.targetLanguage,
            mode: 'library_script',
            nativeLanguage: nativeLang,
            sourceLanguage: sourceLanguage,
            contextNote: payload.contextNote,
            voice: _state.selectedVoiceId,
            inputKind: current.inputKind == CraftInputKind.voice
                ? 'voice'
                : 'text',
            rawSourceText: payload.rawText,
          );
      if (!currentSession() || generation != _draftGeneration) return null;
      if (result is! CraftLongLibraryScriptResult) {
        throw StateError('Unexpected long passage mode response');
      }
      _setState(
        _state.copyWith(longTextPhase: CraftLongTextPhase.synthesizing),
      );
      final synthText = result.translatedText.length > craftMaxLongPassageChars
          ? result.translatedText.substring(0, craftMaxLongPassageChars)
          : result.translatedText;
      final synth = await _ref
          .read(craftSynthesizerProvider)
          .synthesize(
            text: synthText,
            language: _state.targetLanguage,
            voice: _state.selectedVoiceId,
          );
      if (!currentSession() || generation != _draftGeneration) return null;
      final timelineJson030 = await buildCraftPrimaryTimelineJsonGated(
        synth.wordBoundaries,
        language: _state.targetLanguage,
      );
      if (!currentSession() || generation != _draftGeneration) return null;
      final enriched = await _ref
          .read(craftTimelineEnricherProvider)
          .enrich(
            timelineJson: timelineJson030,
            audioBytes: synth.audioBytes,
            language: _state.targetLanguage,
          );
      if (!currentSession() || generation != _draftGeneration) return null;
      final mediaId = await _ref
          .read(craftLibraryRepositoryProvider)
          .importCraftedFromText(
            audioBytes: synth.audioBytes,
            audioFormat: synth.format,
            learningLanguage: _state.targetLanguage,
            sourceLanguage: sourceLanguage,
            text: result.sourceText,
            normalizedText: synthText,
            primaryTimelineJson: enriched,
            voice: _state.selectedVoiceId,
            titleOverride: result.title,
            sourceFlag: 'craft-translate',
            signedInUserId: userId,
          );
      if (!currentSession() || generation != _draftGeneration) return null;
      _setState(
        _state.copyWith(
          clearDraftReview: true,
          clearLongPassageAction: true,
          clearLongTextPhase: true,
        ),
      );
      return mediaId;
    } on Object catch (e, st) {
      _log.warning('confirmDraftToLibrary failed: $e', e, st);
      if (currentSession() && generation == _draftGeneration) {
        _setState(
          _state.copyWith(
            clearLongPassageAction: true,
            clearLongTextPhase: true,
            failure: mapCraftFailure(e, isVoice: false),
          ),
        );
      }
      return null;
    }
  }

  Future<int?> _confirmDraftExtractCardsImpl(
    CraftDraftReviewSubmitPayload payload,
  ) async {
    final current = _state.draftReview;
    if (current == null) return null;
    final userId = _currentUserId();
    if (userId == null) {
      _setState(_state.copyWith(failure: const CraftSignInRequiredFailure()));
      return null;
    }
    final trimmed = payload.editedText.trim();
    if (!meetsCraftMinTextLength(trimmed) ||
        trimmed.length > craftMaxLongPassageChars) {
      return null;
    }
    final generation = ++_draftGeneration;
    final currentSession = _sessionEnv.guard(userId);
    final nativeLang = _ref
        .read(appPreferencesCtrlProvider)
        .valueOrNull
        ?.effectiveNativeLanguage;
    final detected = current.draft.detectedLanguage?.trim();
    final sourceLanguage = (detected != null && detected.isNotEmpty)
        ? craftBaseLanguage(detected)
        : null;
    _setState(
      _state.copyWith(
        longPassageAction: CraftLongPassageAction.extractCards,
        clearFailure: true,
      ),
    );
    try {
      final result = await _ref
          .read(craftAiApiProvider)
          .runLongPassage(
            text: trimmed,
            targetLanguage: _state.targetLanguage,
            mode: 'extract_cards',
            nativeLanguage: nativeLang,
            sourceLanguage: sourceLanguage,
            contextNote: payload.contextNote,
            voice: _state.selectedVoiceId,
            inputKind: current.inputKind == CraftInputKind.voice
                ? 'voice'
                : 'text',
            rawSourceText: payload.rawText,
          );
      if (!currentSession() || generation != _draftGeneration) return null;
      if (result is! CraftLongExtractCardsResult) {
        throw StateError('Unexpected long passage mode response');
      }
      final dao = _ref.read(appDatabaseProvider).craftEntryDao;
      final added = <String, CraftEntryModel>{};
      for (final entry in result.entries) {
        if (!currentSession() || generation != _draftGeneration) return null;
        await dao.insertRow(entry.toRow(serverUpdatedAt: entry.updatedAt));
        added[entry.id] = entry;
      }
      if (!currentSession() || generation != _draftGeneration) return null;
      _knownEntries = {..._knownEntries, ...added};
      _setState(
        _state.copyWith(
          clearDraftReview: true,
          clearLongPassageAction: true,
          focusedEntryId: result.entries.isNotEmpty
              ? result.entries.first.id
              : _state.focusedEntryId,
        ),
      );
      return result.entries.length;
    } on Object catch (e, st) {
      _log.warning('confirmDraftExtractCards failed: $e', e, st);
      if (currentSession() && generation == _draftGeneration) {
        _setState(
          _state.copyWith(
            clearLongPassageAction: true,
            failure: mapCraftFailure(e, isVoice: false),
          ),
        );
      }
      return null;
    }
  }

  Future<({String? text, CraftFailure? failure})> _dictateComposerAudioImpl(
    String audioPath,
  ) async {
    try {
      final userId = _currentUserId();
      if (userId == null) {
        return (text: null, failure: const CraftSignInRequiredFailure());
      }
      final currentSession = _sessionEnv.guard(userId);
      final nativeLang = _ref
          .read(appPreferencesCtrlProvider)
          .valueOrNull
          ?.effectiveNativeLanguage;
      final draft = await _ref
          .read(craftAiApiProvider)
          .prepareDraft(
            audioFilePath: audioPath,
            audioFilename: p.basename(audioPath),
            targetLanguage: _state.targetLanguage,
            nativeLanguage: nativeLang,
            voice: _state.selectedVoiceId,
          );
      if (!currentSession()) return (text: null, failure: null);
      final text = draft.cleanedText.trim().isNotEmpty
          ? draft.cleanedText.trim()
          : draft.rawText.trim();
      return (text: text.isEmpty ? null : text, failure: null);
    } on Object catch (e, st) {
      _log.warning('composer dictation failed: $e', e, st);
      return (text: null, failure: mapCraftFailure(e, isVoice: true));
    } finally {
      await deleteFileIfExists(audioPath, log: _log);
    }
  }
}
