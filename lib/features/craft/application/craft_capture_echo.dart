part of 'craft_capture_coordinator.dart';

extension _CraftCaptureEcho on CraftCaptureCoordinator {
  Future<void> _startEchoImpl(CraftEntryModel entry) async {
    if (_phase != _CapturePhase.idle || (_isAssessmentBusy?.call() ?? false)) {
      return;
    }
    _focusEntry(entry.id);
    final generation = ++_generation;
    _phase = _CapturePhase.echoStarting;
    _captureUserId = env.currentUserId;
    _activeEchoEntryId = entry.id;
    _referenceVariant = entry.activeVariant;
    _referenceText = entry.activeText;
    final channel = _channel;
    env.patchState(
      (state) =>
          state.copyWith(startingEchoEntryId: entry.id, clearFailure: true),
    );
    _syncCaptureActive();
    await _beforeCapture();
    if (!env.isMounted ||
        generation != _generation ||
        _phase != _CapturePhase.echoStarting) {
      if (_phase == _CapturePhase.echoStarting && generation == _generation) {
        _resetEchoState();
      }
      _syncCaptureActive();
      return;
    }
    final MicCaptureSession mic;
    try {
      mic = await channel.start(
        filename:
            'craft_echo_${CraftMiniEchoTakeStore.safeComponent(entry.id)}_${_uuid.v4()}.wav',
      );
    } on Object catch (e, st) {
      if (!env.isMounted || generation != _generation) return;
      _captureLog.warning('startMiniEcho failed: $e', e, st);
      _resetEchoState();
      env.patchState(
        (state) => state.copyWith(
          clearStartingEchoEntryId: true,
          failure: const CraftAsrFailure(),
        ),
      );
      _syncCaptureActive();
      return;
    }
    if (!env.isMounted) {
      if (_phase == _CapturePhase.echoStarting && generation == _generation) {
        _resetEchoState();
      }
      await mic.cancel();
      await mic.dispose();
      return;
    }
    if (generation != _generation ||
        _phase != _CapturePhase.echoStarting ||
        _activeEchoEntryId != entry.id) {
      if (_phase == _CapturePhase.echoStarting && generation == _generation) {
        _resetEchoState();
      }
      await channel.cancelMic(mic);
      _syncCaptureActive();
      return;
    }
    _phase = _CapturePhase.echoRecording;
    env.patchState(
      (state) => state.copyWith(
        recordingEchoEntryId: entry.id,
        clearStartingEchoEntryId: true,
      ),
    );
    _syncCaptureActive();
  }

  Future<CraftCapturedEchoTake?> _stopEchoImpl(CraftEntryModel entry) async {
    if (_phase != _CapturePhase.echoRecording ||
        _activeEchoEntryId != entry.id) {
      return null;
    }
    final generation = _generation;
    final originatingUserId = _captureUserId ?? env.currentUserId;
    final currentSession = env.guard(originatingUserId);
    final referenceVariant = _referenceVariant ?? entry.activeVariant;
    final referenceText =
        _referenceText ?? entry.textForVariant(referenceVariant);
    _resetEchoState(phase: _CapturePhase.echoStopping);
    env.patchState((state) => state.copyWith(clearRecordingEchoEntryId: true));
    _syncCaptureActive();
    String? wavPath;
    try {
      wavPath = await _channel.stop();
    } finally {
      if (_phase == _CapturePhase.echoStopping) {
        _phase = _CapturePhase.idle;
      }
      _syncCaptureActive();
    }
    if (!env.isMounted ||
        generation != _generation ||
        originatingUserId == null ||
        !currentSession() ||
        wavPath == null ||
        wavPath.isEmpty) {
      await deleteFileIfExists(wavPath, log: _captureLog);
      return null;
    }
    return (
      wavPath: wavPath,
      originatingUserId: originatingUserId,
      referenceVariant: referenceVariant,
      referenceText: referenceText,
    );
  }

  Future<void> _cancelEchoImpl(String entryId) async {
    if (_phase == _CapturePhase.echoStarting && _activeEchoEntryId == entryId) {
      ++_generation;
      _resetEchoState();
      if (env.isMounted) {
        env.patchState(
          (state) => state.copyWith(clearStartingEchoEntryId: true),
        );
      }
      _syncCaptureActive();
      return;
    }
    if (_phase != _CapturePhase.echoRecording ||
        _activeEchoEntryId != entryId) {
      return;
    }
    ++_generation;
    _resetEchoState(phase: _CapturePhase.echoStopping);
    if (env.isMounted) {
      env.patchState(
        (state) => state.copyWith(clearRecordingEchoEntryId: true),
      );
    }
    _syncCaptureActive();
    try {
      await _channel.cancel();
    } finally {
      if (_phase == _CapturePhase.echoStopping) {
        _phase = _CapturePhase.idle;
      }
      _syncCaptureActive();
    }
  }
}
