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

part 'craft_capture_echo.dart';
part 'craft_capture_voice.dart';

/// Maximum Craft voice capture duration so 16 kHz mono WAV stays under 2 MiB.
const Duration kCraftMaxVoiceDuration = Duration(seconds: 60);

const _uuid = Uuid();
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
    required this._beforeCapture,
    required this._publishAmplitude,
    required this._publishCaptureActive,
    required this._focusEntry,
    Timer Function(Duration, void Function()) Function()? readTimerFactory,
    this._isAssessmentBusy,
  }) : _readTimerFactory = readTimerFactory ?? (() => Timer.new);

  final CraftSessionEnv env;
  final CraftCaptureSession Function() _newCaptureChannel;
  final Future<void> Function() _beforeCapture;
  final void Function(double amplitudeDb) _publishAmplitude;
  final void Function(bool active) _publishCaptureActive;
  final void Function(String entryId) _focusEntry;
  final Timer Function(Duration, void Function()) Function() _readTimerFactory;
  final bool Function()? _isAssessmentBusy;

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

  Future<void> startVoice() => _startVoiceImpl();

  Future<void> stopAndSubmitVoice(
    Future<void> Function(String audioPath, String originatingUserId)
    onSubmitClip,
  ) => _stopAndSubmitVoiceImpl(onSubmitClip);

  Future<void> cancelVoice() => _cancelVoiceImpl();

  Future<void> startEcho(CraftEntryModel entry) => _startEchoImpl(entry);

  Future<CraftCapturedEchoTake?> stopEcho(CraftEntryModel entry) =>
      _stopEchoImpl(entry);

  Future<void> cancelEcho(String entryId) => _cancelEchoImpl(entryId);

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
    _resetEchoState();
    _cappedUserId = null;
    _limitStopInFlight = null;
    _limitClaimedBySubmit = null;
    final cappedPath = _cappedPath;
    _cappedPath = null;
    await deleteFileIfExists(cappedPath, log: _captureLog);
    await _capture?.dispose();
    _capture = null;
  }

  void _syncCaptureActive() {
    if (!env.isMounted) {
      _publishCaptureActive(false);
      return;
    }
    _publishCaptureActive(_phase != _CapturePhase.idle);
  }

  void _resetEchoState({_CapturePhase phase = _CapturePhase.idle}) {
    _phase = phase;
    _captureUserId = null;
    _activeEchoEntryId = null;
    _referenceVariant = null;
    _referenceText = null;
  }

  void _cancelDurationTimer() {
    _maxDurationTimer?.cancel();
    _maxDurationTimer = null;
  }
}
