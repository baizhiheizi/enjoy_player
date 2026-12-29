part of 'craft_capture_coordinator.dart';

extension _CraftCaptureVoice on CraftCaptureCoordinator {
  void _failVoiceStart() {
    _phase = _CapturePhase.idle;
    _captureUserId = null;
    _resetVoiceTiming();
    env.patchState(
      (state) => state.copyWith(
        isStartingCapture: false,
        isCapturing: false,
        isVoicePaused: false,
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
    _cappedLimitReached = false;
    _resetVoiceTiming();
    _voiceMaxDurationMs = math.max(
      1000,
      _readMaxVoiceDuration().inMilliseconds,
    );
    final channel = _channel;
    env.patchState(
      (state) => state.copyWith(
        isStartingCapture: true,
        isVoicePaused: false,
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
              ? state.copyWith(isStartingCapture: false, isVoicePaused: false)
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
          if (!env.isMounted || _isVoicePaused) return;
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
              ? state.copyWith(isStartingCapture: false, isVoicePaused: false)
              : state,
        );
      }
      _syncCaptureActive();
      return;
    }
    _phase = _CapturePhase.voiceRecording;
    _voiceAccumulatedMs = 0;
    _voiceSegmentStartedAt = _clock();
    _isVoicePaused = false;
    env.patchState(
      (state) => state.copyWith(
        isStartingCapture: false,
        isCapturing: true,
        isVoicePaused: false,
        isVoiceLimitReached: false,
        clearFailure: true,
      ),
    );
    _publishAmplitude(-60);
    _scheduleLimitTimer(
      Duration(milliseconds: _voiceMaxDurationMs),
      generation,
      originatingUserId,
    );
    _syncCaptureActive();
  }

  void _scheduleLimitTimer(
    Duration remaining,
    int generation,
    String originatingUserId,
  ) {
    _cancelDurationTimer();
    _maxDurationTimer = _readTimerFactory()(
      remaining,
      () => unawaited(_stopAtLimit(generation, originatingUserId)),
    );
  }

  void _accumulateActiveSegment() {
    final startedAt = _voiceSegmentStartedAt;
    if (startedAt == null) return;
    _voiceAccumulatedMs += math.max(
      0,
      _clock().difference(startedAt).inMilliseconds,
    );
    _voiceSegmentStartedAt = null;
  }

  Future<bool> _pauseVoiceImpl() async {
    if (_phase != _CapturePhase.voiceRecording ||
        _isVoicePaused ||
        _cappedPath != null) {
      return false;
    }
    final generation = _generation;
    final paused = await _channel.pause();
    if (!paused ||
        !env.isMounted ||
        generation != _generation ||
        _phase != _CapturePhase.voiceRecording) {
      return false;
    }
    _accumulateActiveSegment();
    _isVoicePaused = true;
    _cancelDurationTimer();
    _publishAmplitude(-60);
    env.patchState((state) => state.copyWith(isVoicePaused: true));
    return true;
  }

  Future<bool> _resumeVoiceImpl() async {
    if (_phase != _CapturePhase.voiceRecording ||
        !_isVoicePaused ||
        _cappedPath != null) {
      return false;
    }
    final generation = _generation;
    final originatingUserId = _captureUserId;
    if (originatingUserId == null) return false;
    final remainingMs = _voiceMaxDurationMs - _voiceAccumulatedMs;
    if (remainingMs <= 0) {
      _isVoicePaused = false;
      env.patchState((state) => state.copyWith(isVoicePaused: false));
      unawaited(_stopAtLimit(generation, originatingUserId));
      return false;
    }
    final resumed = await _channel.resume();
    if (!resumed ||
        !env.isMounted ||
        generation != _generation ||
        _phase != _CapturePhase.voiceRecording) {
      return false;
    }
    _isVoicePaused = false;
    _voiceSegmentStartedAt = _clock();
    env.patchState((state) => state.copyWith(isVoicePaused: false));
    _scheduleLimitTimer(
      Duration(milliseconds: remainingMs),
      generation,
      originatingUserId,
    );
    return true;
  }

  Future<void> _stopAtLimit(int generation, String originatingUserId) async {
    final currentSession = env.guard(originatingUserId);
    if (!env.isMounted ||
        generation != _generation ||
        _phase != _CapturePhase.voiceRecording ||
        !currentSession()) {
      return;
    }
    _accumulateActiveSegment();
    _isVoicePaused = false;
    _cappedLimitReached = true;
    env.patchState(
      (state) =>
          state.copyWith(isVoiceLimitReached: true, isVoicePaused: false),
    );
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

  Future<int> _resolveClipDurationMs(File file, bool limitReached) async {
    final elapsedMs = _voiceAccumulatedMs;
    if (limitReached) return math.max(elapsedMs, _voiceMaxDurationMs);
    if (elapsedMs > 0) return elapsedMs;
    try {
      final bytes = await file.readAsBytes();
      return wavDurationMsFromBytes(bytes) ?? 0;
    } on Object catch (e) {
      _captureLog.fine('wavDurationMsFromBytes fallback failed: $e');
      return 0;
    }
  }

  Future<void> _stopAndSubmitVoiceImpl(
    Future<bool> Function(CraftCapturedVoiceClip clip) onSubmitClip,
  ) async {
    _cancelDurationTimer();
    if (_phase == _CapturePhase.voiceStarting) {
      ++_generation;
      _captureUserId = null;
      _cappedLimitReached = false;
      _resetVoiceTiming();
      _phase = _CapturePhase.idle;
      env.patchState(
        (state) => state.copyWith(
          isStartingCapture: false,
          isCapturing: false,
          isVoicePaused: false,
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
    _accumulateActiveSegment();
    final generation = _generation;
    final originatingUserId = _cappedUserId ?? _captureUserId;
    final limitReached = _cappedLimitReached || canClaimInFlightLimit;
    final currentSession = env.guard(originatingUserId);
    _captureUserId = null;
    _cappedUserId = null;
    _cappedLimitReached = false;
    final existingCappedPath = _cappedPath;
    _cappedPath = null;
    final inFlightLimitStop = _limitStopInFlight;
    _isVoicePaused = false;
    env.patchState(
      (state) => state.copyWith(
        isCapturing: false,
        isVoicePaused: false,
        isVoiceLimitReached: false,
      ),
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
    var keepFile = false;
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
      final durationMs = await _resolveClipDurationMs(file, limitReached);
      if (!env.isMounted || !currentSession() || generation != _generation) {
        return;
      }
      keepFile = await onSubmitClip((
        path: path,
        originatingUserId: originatingUserId,
        durationMs: durationMs,
        byteLength: length,
        limitReached: limitReached,
      ));
    } finally {
      _resetVoiceTiming();
      if (!keepFile) {
        await deleteFileIfExists(path, log: _captureLog);
      }
    }
  }

  Future<void> _cancelVoiceImpl() async {
    _cancelDurationTimer();
    ++_generation;
    _captureUserId = null;
    _cappedUserId = null;
    _cappedLimitReached = false;
    _resetVoiceTiming();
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
            isVoicePaused: false,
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
          (state) => state.copyWith(
            isCapturing: false,
            isVoicePaused: false,
            isVoiceLimitReached: false,
          ),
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
        (state) => state.copyWith(
          isCapturing: false,
          isVoicePaused: false,
          isVoiceLimitReached: false,
        ),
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
