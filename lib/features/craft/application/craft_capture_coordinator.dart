/// Single mic-capture state machine for Craft 2.0 (voice dock and Mini-Echo).
library;

import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import 'package:enjoy_player/core/audio/mic_capture_session.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/utils/file_cleanup.dart';
import 'package:enjoy_player/features/craft/application/craft_capture_session.dart';
import 'package:enjoy_player/features/craft/application/craft_mini_echo_service.dart';
import 'package:enjoy_player/features/craft/application/craft_session_env.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/domain/craft_failure.dart';

/// Maximum Craft voice capture duration so 16 kHz mono WAV stays under 2 MiB.
const Duration kCraftMaxVoiceDuration = Duration(seconds: 60);

final _captureLog = logNamed('craft.capture');

enum _CapturePhase {
  idle,
  voiceStarting,
  voiceRecording,
  voiceStopping,
  echoStarting,
  echoRecording,
  echoStopping,
}

final class CraftCaptureCoordinator {
  CraftCaptureCoordinator({
    required this.env,
    required this._newCaptureChannel,
    required this._stopPlayback,
    required this._stopTakePreview,
    required this._publishAmplitude,
    required this._publishCaptureActive,
    required this._focusEntry,
    Timer Function(Duration, void Function()) Function()? readTimerFactory,
    this._isAssessmentBusy,
  }) : _readTimerFactory = readTimerFactory ?? (() => Timer.new);

  final CraftSessionEnv env;
  final CraftCaptureSession Function() _newCaptureChannel;
  final Future<void> Function() _stopPlayback;
  final Future<void> Function() _stopTakePreview;
  final void Function(double amplitudeDb) _publishAmplitude;
  final void Function(bool active) _publishCaptureActive;
  final void Function(String entryId) _focusEntry;
  final Timer Function(Duration, void Function()) Function() _readTimerFactory;
  final bool Function()? _isAssessmentBusy;

  static const _uuid = Uuid();

  _CapturePhase _phase = _CapturePhase.idle;
  int _generation = 0;
  String? _captureUserId;
  CraftCaptureSession? _capture;
  Timer? _maxDurationTimer;
  String? _cappedPath;
  String? _cappedUserId;
  Future<String?>? _limitStopInFlight;
  int? _limitClaimedBySubmit;
  String? _activeEchoEntryId;
  CraftVariant? _referenceVariant;
  String? _referenceText;

  CraftCaptureSession get _channel => _capture ??= _newCaptureChannel();

  bool get isBusy => _phase != _CapturePhase.idle;

  bool isRecordingEcho(String entryId) =>
      _phase == _CapturePhase.echoRecording && _activeEchoEntryId == entryId;

  bool get hasCappedOrInFlightStop =>
      _cappedPath != null || _limitStopInFlight != null;

  void _syncCaptureActive() {
    if (!env.isMounted) {
      _publishCaptureActive(false);
      return;
    }
    _publishCaptureActive(_phase != _CapturePhase.idle);
  }

  Future<void> startVoice() async {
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
    await _stopPlayback();
    await _stopTakePreview();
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
      return;
    } on Object catch (e, st) {
      if (!env.isMounted || generation != _generation) return;
      _captureLog.warning('startVoiceCapture failed: $e', e, st);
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

  Future<void> stopAndSubmitVoice(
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

  Future<void> cancelVoice() async {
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

  Future<void> startEcho(CraftEntryModel entry) async {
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
    await _stopPlayback();
    await _stopTakePreview();
    if (!env.isMounted ||
        generation != _generation ||
        _phase != _CapturePhase.echoStarting) {
      if (_phase == _CapturePhase.echoStarting && generation == _generation) {
        _phase = _CapturePhase.idle;
        _captureUserId = null;
        _activeEchoEntryId = null;
        _referenceVariant = null;
        _referenceText = null;
      }
      _syncCaptureActive();
      return;
    }
    final MicCaptureSession mic;
    try {
      mic = await channel.start(
        filename:
            'craft_echo_${CraftMiniEchoService.safeComponent(entry.id)}_${_uuid.v4()}.wav',
      );
    } on Object catch (e, st) {
      if (!env.isMounted || generation != _generation) return;
      _captureLog.warning('startMiniEcho failed: $e', e, st);
      _phase = _CapturePhase.idle;
      _captureUserId = null;
      _activeEchoEntryId = null;
      _referenceVariant = null;
      _referenceText = null;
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
        _phase = _CapturePhase.idle;
        _captureUserId = null;
        _activeEchoEntryId = null;
        _referenceVariant = null;
        _referenceText = null;
      }
      await mic.cancel();
      await mic.dispose();
      return;
    }
    if (generation != _generation ||
        _phase != _CapturePhase.echoStarting ||
        _activeEchoEntryId != entry.id) {
      if (_phase == _CapturePhase.echoStarting && generation == _generation) {
        _phase = _CapturePhase.idle;
        _captureUserId = null;
        _activeEchoEntryId = null;
        _referenceVariant = null;
        _referenceText = null;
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

  Future<CraftCapturedEchoTake?> stopEcho(CraftEntryModel entry) async {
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
    _captureUserId = null;
    _activeEchoEntryId = null;
    _referenceVariant = null;
    _referenceText = null;
    _phase = _CapturePhase.echoStopping;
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

  Future<void> cancelEcho(String entryId) async {
    if (_phase == _CapturePhase.echoStarting && _activeEchoEntryId == entryId) {
      ++_generation;
      _captureUserId = null;
      _activeEchoEntryId = null;
      _referenceVariant = null;
      _referenceText = null;
      _phase = _CapturePhase.idle;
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
    _captureUserId = null;
    _activeEchoEntryId = null;
    _referenceVariant = null;
    _referenceText = null;
    _phase = _CapturePhase.echoStopping;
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

  Future<void> cancelActive() async {
    switch (_phase) {
      case _CapturePhase.idle:
        if (_cappedPath != null || _limitStopInFlight != null) {
          await cancelVoice();
        }
      case _CapturePhase.voiceStarting:
      case _CapturePhase.voiceRecording:
      case _CapturePhase.voiceStopping:
        await cancelVoice();
      case _CapturePhase.echoStarting:
      case _CapturePhase.echoRecording:
      case _CapturePhase.echoStopping:
        final entryId = _activeEchoEntryId;
        if (entryId != null) {
          await cancelEcho(entryId);
        } else {
          ++_generation;
          _captureUserId = null;
          _referenceVariant = null;
          _referenceText = null;
          if (env.isMounted) {
            env.patchState(
              (state) => state.copyWith(
                clearStartingEchoEntryId: true,
                clearRecordingEchoEntryId: true,
              ),
            );
          }
          _syncCaptureActive();
        }
    }
  }

  void handleAccountSwitch() {
    ++_generation;
    _captureUserId = null;
    _cappedUserId = null;
    _referenceVariant = null;
    _referenceText = null;
    _cancelDurationTimer();
    unawaited(cancelActive());
  }

  Future<void> dispose() async {
    ++_generation;
    _cancelDurationTimer();
    _phase = _CapturePhase.idle;
    _captureUserId = null;
    _cappedUserId = null;
    _activeEchoEntryId = null;
    _referenceVariant = null;
    _referenceText = null;
    _limitStopInFlight = null;
    _limitClaimedBySubmit = null;
    final cappedPath = _cappedPath;
    _cappedPath = null;
    await deleteFileIfExists(cappedPath, log: _captureLog);
    await _capture?.dispose();
    _capture = null;
  }

  void _cancelDurationTimer() {
    _maxDurationTimer?.cancel();
    _maxDurationTimer = null;
  }
}
