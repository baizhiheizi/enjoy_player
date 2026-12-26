part of 'craft_capture_coordinator.dart';

extension _CraftCaptureVoice on CraftCaptureCoordinator {
  void _failVoiceStart() {
    _phase = _CapturePhase.idle;
    _captureUserId = null;
    env.patchState(
      (state) => state.copyWith(
        isStartingCapture: false,
        isCapturing: false,
        isVoiceLimitReached: false,
        failure: const CraftAsrFailure(),
      ),
    );
    _syncCaptureActive();
  }

  Future<void> _startVoiceImpl() async {
    if (_phase != _CapturePhase.idle) return;
    final originatingUserId = env.currentUserId;
    final currentSession = env.guard(originatingUserId);
    if (originatingUserId == null) {
      env.patchState(
        (state) => state.copyWith(failure: const CraftSignInRequiredFailure()),
      );
      return;
    }
    final generation = ++_generation;
    _phase = _CapturePhase.voiceStarting;
    _captureUserId = originatingUserId;
    _cappedPath = null;
    _cappedUserId = null;
    final channel = _channel;
    env.patchState(
      (state) => state.copyWith(
        isStartingCapture: true,
        isVoiceLimitReached: false,
        clearFailure: true,
      ),
    );
    _publishAmplitude(-60);
    _syncCaptureActive();
    await _beforeCapture();
    if (!env.isMounted ||
        generation != _generation ||
        _phase != _CapturePhase.voiceStarting ||
        !currentSession()) {
      if (_phase == _CapturePhase.voiceStarting && generation == _generation) {
        _phase = _CapturePhase.idle;
        _captureUserId = null;
      }
      if (env.isMounted) {
        env.patchState(
          (state) =>
              state.isStartingCapture && _phase != _CapturePhase.voiceStarting
              ? state.copyWith(isStartingCapture: false)
              : state,
        );
      }
      _syncCaptureActive();
      return;
    }
    final MicCaptureSession mic;
    try {
      mic = await channel.start(
        filename: 'craft_voice_${_uuid.v4()}.wav',
        buildConfig: buildCraftMicRecordConfig,
        onAmplitude: (amp) {
          if (!env.isMounted) return;
          _publishAmplitude(amp.current);
        },
      );
    } on MicPermissionDeniedException {
      if (!env.isMounted || generation != _generation) return;
      _failVoiceStart();
      return;
    } on Object catch (e, st) {
      if (!env.isMounted || generation != _generation) return;
      _captureLog.warning('startVoiceCapture failed: $e', e, st);
      _failVoiceStart();
      return;
    }
    if (!env.isMounted) {
      if (_phase == _CapturePhase.voiceStarting && generation == _generation) {
        _phase = _CapturePhase.idle;
        _captureUserId = null;
      }
      await mic.cancel();
      await mic.dispose();
      return;
    }
    if (generation != _generation ||
        _phase != _CapturePhase.voiceStarting ||
        !currentSession()) {
      if (_phase == _CapturePhase.voiceStarting && generation == _generation) {
        _phase = _CapturePhase.idle;
        _captureUserId = null;
      }
      await channel.cancelMic(mic);
      if (env.isMounted) {
        env.patchState(
          (state) =>
              state.isStartingCapture && _phase != _CapturePhase.voiceStarting
              ? state.copyWith(isStartingCapture: false)
              : state,
        );
      }
      _syncCaptureActive();
      return;
    }
    _phase = _CapturePhase.voiceRecording;
    env.patchState(
      (state) => state.copyWith(
        isStartingCapture: false,
        isCapturing: true,
        isVoiceLimitReached: false,
        clearFailure: true,
      ),
    );
    _publishAmplitude(-60);
    _cancelDurationTimer();
    _maxDurationTimer = _readTimerFactory()(
      kCraftMaxVoiceDuration,
      () => unawaited(_stopAtLimit(generation, originatingUserId)),
    );
    _syncCaptureActive();
  }

  Future<void> _stopAtLimit(int generation, String originatingUserId) async {
    final currentSession = env.guard(originatingUserId);
    if (!env.isMounted ||
        generation != _generation ||
        _phase != _CapturePhase.voiceRecording ||
        !currentSession()) {
      return;
    }
    env.patchState((state) => state.copyWith(isVoiceLimitReached: true));
    _publishAmplitude(-60);
    _phase = _CapturePhase.voiceStopping;
    _syncCaptureActive();
    final stopFuture = _channel.stop();
    _limitStopInFlight = stopFuture;
    final path = await stopFuture;
    if (identical(_limitStopInFlight, stopFuture)) {
      _limitStopInFlight = null;
    }
    if (_limitClaimedBySubmit == generation) {
      _limitClaimedBySubmit = null;
      return;
    }
    if (!env.isMounted ||
        generation != _generation ||
        _phase != _CapturePhase.voiceStopping ||
        !currentSession()) {
      if (_phase == _CapturePhase.voiceStopping) {
        _phase = _CapturePhase.idle;
        _syncCaptureActive();
      }
      await deleteFileIfExists(path, log: _captureLog);
      return;
    }
    _phase = _CapturePhase.voiceRecording;
    _cappedPath = path;
    _cappedUserId = originatingUserId;
    _syncCaptureActive();
  }

  Future<void> _stopAndSubmitVoiceImpl(
    Future<void> Function(String audioPath, String originatingUserId)
    onSubmitClip,
  ) async {
    _cancelDurationTimer();
    if (_phase == _CapturePhase.voiceStarting) {
      ++_generation;
      _captureUserId = null;
      _phase = _CapturePhase.idle;
      env.patchState(
        (state) => state.copyWith(
          isStartingCapture: false,
          isCapturing: false,
          isVoiceLimitReached: false,
        ),
      );
      _publishAmplitude(-60);
      _syncCaptureActive();
      return;
    }
    final canClaimInFlightLimit =
        _phase == _CapturePhase.voiceStopping && _limitStopInFlight != null;
    if (_phase != _CapturePhase.voiceRecording && !canClaimInFlightLimit) {
      return;
    }
    final generation = _generation;
    final originatingUserId = _cappedUserId ?? _captureUserId;
    final currentSession = env.guard(originatingUserId);
    _captureUserId = null;
    _cappedUserId = null;
    final existingCappedPath = _cappedPath;
    _cappedPath = null;
    final inFlightLimitStop = _limitStopInFlight;
    env.patchState(
      (state) => state.copyWith(isCapturing: false, isVoiceLimitReached: false),
    );
    _publishAmplitude(-60);
    String? path;
    if (existingCappedPath != null) {
      path = existingCappedPath;
      _phase = _CapturePhase.idle;
      _syncCaptureActive();
    } else if (inFlightLimitStop != null) {
      _limitClaimedBySubmit = generation;
      _phase = _CapturePhase.voiceStopping;
      _syncCaptureActive();
      try {
        path = await inFlightLimitStop;
      } finally {
        if (_phase == _CapturePhase.voiceStopping) {
          _phase = _CapturePhase.idle;
        }
        _syncCaptureActive();
      }
    } else {
      _phase = _CapturePhase.voiceStopping;
      _syncCaptureActive();
      try {
        path = await _channel.stop();
      } finally {
        if (_phase == _CapturePhase.voiceStopping) {
          _phase = _CapturePhase.idle;
        }
        _syncCaptureActive();
      }
    }
    try {
      if (!env.isMounted) return;
      if (originatingUserId == null ||
          !currentSession() ||
          generation != _generation) {
        return;
      }
      if (path == null || path.isEmpty) return;

      final file = File(path);
      if (!await file.exists()) return;
      final length = await file.length();
      if (!env.isMounted || !currentSession() || generation != _generation) {
        return;
      }
      _captureLog.info(
        'Craft voice captured: bytes=$length file=${p.basename(path)}',
      );
      if (length < 128) {
        env.patchState(
          (state) =>
              state.copyWith(failure: const CraftEmptyTranscriptFailure()),
        );
        return;
      }
      if (length > 2 * 1024 * 1024) {
        _captureLog.warning(
          'Craft voice clip exceeds 2 MiB limit: bytes=$length',
        );
        env.patchState(
          (state) => state.copyWith(failure: const CraftAsrFailure()),
        );
        return;
      }

      await onSubmitClip(path, originatingUserId);
    } finally {
      await deleteFileIfExists(path, log: _captureLog);
    }
  }

  Future<void> _cancelVoiceImpl() async {
    _cancelDurationTimer();
    ++_generation;
    _captureUserId = null;
    _cappedUserId = null;
    final cappedPath = _cappedPath;
    _cappedPath = null;
    final inFlightLimitStop = _limitStopInFlight;
    if (_phase == _CapturePhase.voiceStarting) {
      _phase = _CapturePhase.idle;
      if (env.isMounted) {
        env.patchState(
          (state) => state.copyWith(
            isStartingCapture: false,
            isCapturing: false,
            isVoiceLimitReached: false,
          ),
        );
        _publishAmplitude(-60);
      }
      _syncCaptureActive();
      await deleteFileIfExists(cappedPath, log: _captureLog);
      return;
    }
    if (_phase == _CapturePhase.voiceStopping) {
      if (env.isMounted) {
        env.patchState(
          (state) =>
              state.copyWith(isCapturing: false, isVoiceLimitReached: false),
        );
        _publishAmplitude(-60);
      }
      if (inFlightLimitStop != null) {
        _syncCaptureActive();
        final stoppedPath = await inFlightLimitStop;
        if (_phase == _CapturePhase.voiceStopping) {
          _phase = _CapturePhase.idle;
        }
        _syncCaptureActive();
        await deleteFileIfExists(stoppedPath, log: _captureLog);
      }
      await deleteFileIfExists(cappedPath, log: _captureLog);
      return;
    }
    if (_phase != _CapturePhase.voiceRecording &&
        cappedPath == null &&
        inFlightLimitStop == null) {
      return;
    }
    if (env.isMounted) {
      env.patchState(
        (state) =>
            state.copyWith(isCapturing: false, isVoiceLimitReached: false),
      );
      _publishAmplitude(-60);
    }
    if (cappedPath != null) {
      if (_phase == _CapturePhase.voiceRecording) {
        _phase = _CapturePhase.idle;
      }
      _syncCaptureActive();
      await deleteFileIfExists(cappedPath, log: _captureLog);
      return;
    }
    if (inFlightLimitStop != null) {
      _phase = _CapturePhase.voiceStopping;
      _syncCaptureActive();
      final stoppedPath = await inFlightLimitStop;
      if (_phase == _CapturePhase.voiceStopping) {
        _phase = _CapturePhase.idle;
      }
      _syncCaptureActive();
      await deleteFileIfExists(stoppedPath, log: _captureLog);
      return;
    }
    _phase = _CapturePhase.voiceStopping;
    _syncCaptureActive();
    try {
      await _channel.cancel();
    } finally {
      if (_phase == _CapturePhase.voiceStopping) {
        _phase = _CapturePhase.idle;
      }
      _syncCaptureActive();
    }
  }
}
