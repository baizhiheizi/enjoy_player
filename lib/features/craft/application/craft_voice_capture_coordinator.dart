/// Craft voice-dock capture: the 60-second limit timer, the capped-clip
/// claim race between the limit stop and an explicit submit/cancel, and the
/// generation guards that discard stale or cross-account captures.
///
/// A PORO over a narrow scope seam — closures over live state reads/writes,
/// lazy provider reads, and the SSE submit callback, never a raw `Ref`.
library;

import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import 'package:enjoy_player/core/audio/mic_capture_session.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/utils/file_cleanup.dart';
import 'package:enjoy_player/features/craft/application/craft_capture_session.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_state.dart';
import 'package:enjoy_player/features/craft/domain/craft_failure.dart';

final _voiceLog = logNamed('craft.voiceCapture');

/// Maximum Craft voice capture duration so 16 kHz mono WAV stays under 2 MiB.
const Duration kCraftMaxVoiceDuration = Duration(seconds: 60);

/// The state + dependency seam between [CraftVoiceCaptureCoordinator] and
/// the owning controller: closures the controller binds to its own live
/// state and provider reads — never a raw `Ref`.
final class CraftVoiceCaptureScope {
  CraftVoiceCaptureScope({
    required this.isMounted,
    required this.readCurrentUserId,
    required this.readState,
    required this.updateState,
    required this.publishCaptureAmplitude,
    required this.syncCaptureActive,
    required this.newCaptureChannel,
    required this.readTimerFactory,
    required this.stopPlayback,
    required this.stopTakePreview,
    required this.submitVoiceStream,
    required this.isStoppingEcho,
  });

  /// Whether the controller is still mounted; the coordinator skips
  /// non-state side effects when it is not.
  final bool Function() isMounted;

  final String? Function() readCurrentUserId;

  final CraftEntriesState Function() readState;

  /// Applies [patch] to the live state; mounted-gating is controller policy.
  final void Function(
    CraftEntriesState Function(CraftEntriesState current) patch,
  )
  updateState;

  /// Forwards one mic amplitude tick (dBFS) to the meter listenable without
  /// touching [CraftEntriesState], so 10 Hz ticks never rebuild the feed.
  final void Function(double amplitudeDb) publishCaptureAmplitude;

  /// Republishes the global capture-active flag from live state; publishes
  /// false while unmounted.
  final void Function() syncCaptureActive;

  /// Creates a fresh capture channel bound to the user's input device.
  final CraftCaptureSession Function() newCaptureChannel;

  /// The current maximum-duration timer factory (controller-owned seam).
  final Timer Function(Duration, void Function()) Function() readTimerFactory;

  final Future<void> Function() stopPlayback;

  final Future<void> Function() stopTakePreview;

  /// Streams the finished voice clip at [audioPath] for [originatingUserId].
  final Future<void> Function(String audioPath, String originatingUserId)
  submitVoiceStream;

  /// Whether a Mini-Echo stop is currently in flight.
  final bool Function() isStoppingEcho;
}

final class CraftVoiceCaptureCoordinator {
  CraftVoiceCaptureCoordinator({required this.scope});

  final CraftVoiceCaptureScope scope;

  static const _uuid = Uuid();

  CraftCaptureSession? _capture;
  Timer? _maxDurationTimer;
  int _startGeneration = 0;
  String? _captureUserId;
  String? _cappedPath;
  String? _cappedUserId;
  Future<String?>? _limitStopInFlight;
  int? _limitClaimedBySubmit;
  bool _isStopping = false;

  CraftCaptureSession get _channel => _capture ??= scope.newCaptureChannel();

  /// Whether a voice stop started by this coordinator is in flight.
  bool get isStoppingVoice => _isStopping;

  /// Whether a limit-capped clip or an in-flight limit stop exists.
  bool get hasCappedOrInFlightStop =>
      _cappedPath != null || _limitStopInFlight != null;

  void _update(CraftEntriesState Function(CraftEntriesState current) patch) =>
      scope.updateState(patch);

  Future<void> start() async {
    final state = scope.readState();
    if (state.isCapturing ||
        state.isStartingCapture ||
        _isStopping ||
        state.recordingEchoEntryId != null ||
        state.startingEchoEntryId != null ||
        scope.isStoppingEcho()) {
      return;
    }
    final originatingUserId = scope.readCurrentUserId();
    if (originatingUserId == null) {
      _update(
        (state) => state.copyWith(failure: const CraftSignInRequiredFailure()),
      );
      return;
    }
    final generation = ++_startGeneration;
    final channel = _channel;
    _captureUserId = originatingUserId;
    _cappedPath = null;
    _cappedUserId = null;
    _update(
      (state) => state.copyWith(
        isStartingCapture: true,
        isVoiceLimitReached: false,
        clearFailure: true,
      ),
    );
    scope.publishCaptureAmplitude(-60);
    scope.syncCaptureActive();
    await scope.stopPlayback();
    await scope.stopTakePreview();
    if (!scope.isMounted() ||
        generation != _startGeneration ||
        !scope.readState().isStartingCapture ||
        scope.readCurrentUserId() != originatingUserId) {
      _captureUserId = null;
      if (scope.isMounted() && scope.readState().isStartingCapture) {
        _update((state) => state.copyWith(isStartingCapture: false));
        scope.syncCaptureActive();
      }
      return;
    }
    final MicCaptureSession mic;
    try {
      mic = await channel.start(
        filename: 'craft_voice_${_uuid.v4()}.wav',
        buildConfig: buildCraftMicRecordConfig,
        onAmplitude: (amp) {
          if (!scope.isMounted()) return;
          scope.publishCaptureAmplitude(amp.current);
        },
      );
    } on MicPermissionDeniedException {
      if (!scope.isMounted() || generation != _startGeneration) return;
      _captureUserId = null;
      _update(
        (state) => state.copyWith(
          isStartingCapture: false,
          isCapturing: false,
          isVoiceLimitReached: false,
          failure: const CraftAsrFailure(),
        ),
      );
      scope.syncCaptureActive();
      return;
    } on Object catch (e, st) {
      if (!scope.isMounted() || generation != _startGeneration) return;
      _voiceLog.warning('startVoiceCapture failed: $e', e, st);
      _captureUserId = null;
      _update(
        (state) => state.copyWith(
          isStartingCapture: false,
          isCapturing: false,
          isVoiceLimitReached: false,
          failure: const CraftAsrFailure(),
        ),
      );
      scope.syncCaptureActive();
      return;
    }
    if (!scope.isMounted()) {
      _captureUserId = null;
      await mic.cancel();
      await mic.dispose();
      return;
    }
    if (generation != _startGeneration ||
        !scope.readState().isStartingCapture ||
        scope.readCurrentUserId() != originatingUserId) {
      _captureUserId = null;
      await channel.cancelMic(mic);
      if (scope.isMounted() && scope.readState().isStartingCapture) {
        _update((state) => state.copyWith(isStartingCapture: false));
        scope.syncCaptureActive();
      }
      return;
    }
    _update(
      (state) => state.copyWith(
        isStartingCapture: false,
        isCapturing: true,
        isVoiceLimitReached: false,
        clearFailure: true,
      ),
    );
    scope.publishCaptureAmplitude(-60);
    _cancelDurationTimer();
    _maxDurationTimer = scope.readTimerFactory()(
      kCraftMaxVoiceDuration,
      () => unawaited(_stopAtLimit(generation, originatingUserId)),
    );
    scope.syncCaptureActive();
  }

  Future<void> _stopAtLimit(int generation, String originatingUserId) async {
    if (!scope.isMounted() ||
        generation != _startGeneration ||
        !scope.readState().isCapturing ||
        scope.readCurrentUserId() != originatingUserId) {
      return;
    }
    _update((state) => state.copyWith(isVoiceLimitReached: true));
    scope.publishCaptureAmplitude(-60);
    _isStopping = true;
    scope.syncCaptureActive();
    final stopFuture = _channel.stop().whenComplete(() {
      _isStopping = false;
      scope.syncCaptureActive();
    });
    _limitStopInFlight = stopFuture;
    final path = await stopFuture;
    if (identical(_limitStopInFlight, stopFuture)) {
      _limitStopInFlight = null;
    }
    if (_limitClaimedBySubmit == generation) {
      _limitClaimedBySubmit = null;
      return;
    }
    if (!scope.isMounted() ||
        generation != _startGeneration ||
        !scope.readState().isCapturing ||
        scope.readCurrentUserId() != originatingUserId) {
      await deleteFileIfExists(path, log: _voiceLog);
      return;
    }
    _cappedPath = path;
    _cappedUserId = originatingUserId;
  }

  Future<void> stopAndSubmit() async {
    _cancelDurationTimer();
    if (scope.readState().isStartingCapture) {
      _startGeneration++;
      _captureUserId = null;
      _update(
        (state) => state.copyWith(
          isStartingCapture: false,
          isCapturing: false,
          isVoiceLimitReached: false,
        ),
      );
      scope.publishCaptureAmplitude(-60);
      scope.syncCaptureActive();
      return;
    }
    if (!scope.readState().isCapturing) return;
    final generation = _startGeneration;
    final originatingUserId = _cappedUserId ?? _captureUserId;
    _captureUserId = null;
    _cappedUserId = null;
    final existingCappedPath = _cappedPath;
    _cappedPath = null;
    final inFlightLimitStop = _limitStopInFlight;
    _update(
      (state) => state.copyWith(isCapturing: false, isVoiceLimitReached: false),
    );
    scope.publishCaptureAmplitude(-60);
    String? path;
    if (existingCappedPath != null) {
      path = existingCappedPath;
      scope.syncCaptureActive();
    } else if (inFlightLimitStop != null) {
      _limitClaimedBySubmit = generation;
      scope.syncCaptureActive();
      path = await inFlightLimitStop;
    } else {
      _isStopping = true;
      scope.syncCaptureActive();
      try {
        path = await _channel.stop();
      } finally {
        _isStopping = false;
        scope.syncCaptureActive();
      }
    }
    try {
      if (!scope.isMounted()) {
        scope.syncCaptureActive();
        return;
      }
      if (originatingUserId == null ||
          scope.readCurrentUserId() != originatingUserId ||
          generation != _startGeneration) {
        return;
      }
      if (path == null || path.isEmpty) return;

      final file = File(path);
      if (!await file.exists()) return;
      final length = await file.length();
      if (!scope.isMounted() ||
          scope.readCurrentUserId() != originatingUserId ||
          generation != _startGeneration) {
        return;
      }
      _voiceLog.info(
        'Craft voice captured: bytes=$length file=${p.basename(path)}',
      );
      if (length < 128) {
        _update(
          (state) =>
              state.copyWith(failure: const CraftEmptyTranscriptFailure()),
        );
        return;
      }
      if (length > 2 * 1024 * 1024) {
        _voiceLog.warning(
          'Craft voice clip exceeds 2 MiB limit: bytes=$length',
        );
        _update((state) => state.copyWith(failure: const CraftAsrFailure()));
        return;
      }

      await scope.submitVoiceStream(path, originatingUserId);
    } finally {
      await deleteFileIfExists(path, log: _voiceLog);
    }
  }

  Future<void> cancel() async {
    _cancelDurationTimer();
    _startGeneration++;
    _captureUserId = null;
    _cappedUserId = null;
    final cappedPath = _cappedPath;
    _cappedPath = null;
    final inFlightLimitStop = _limitStopInFlight;
    if (scope.readState().isStartingCapture) {
      if (!scope.isMounted()) {
        scope.syncCaptureActive();
        await deleteFileIfExists(cappedPath, log: _voiceLog);
        return;
      }
      _update(
        (state) => state.copyWith(
          isStartingCapture: false,
          isCapturing: false,
          isVoiceLimitReached: false,
        ),
      );
      scope.publishCaptureAmplitude(-60);
      scope.syncCaptureActive();
      await deleteFileIfExists(cappedPath, log: _voiceLog);
      return;
    }
    if (!scope.readState().isCapturing &&
        cappedPath == null &&
        inFlightLimitStop == null) {
      return;
    }
    if (scope.isMounted()) {
      _update(
        (state) =>
            state.copyWith(isCapturing: false, isVoiceLimitReached: false),
      );
      scope.publishCaptureAmplitude(-60);
    }
    if (cappedPath != null) {
      await deleteFileIfExists(cappedPath, log: _voiceLog);
      scope.syncCaptureActive();
      return;
    }
    if (inFlightLimitStop != null) {
      if (scope.isMounted()) {
        scope.syncCaptureActive();
      }
      final stoppedPath = await inFlightLimitStop;
      await deleteFileIfExists(stoppedPath, log: _voiceLog);
      scope.syncCaptureActive();
      return;
    }
    _isStopping = true;
    if (scope.isMounted()) {
      scope.syncCaptureActive();
    }
    try {
      await _channel.cancel();
    } finally {
      _isStopping = false;
      scope.syncCaptureActive();
    }
  }

  /// Invalidates a pending start after an account switch.
  void handleAccountSwitch() {
    _startGeneration++;
    _captureUserId = null;
    _cancelDurationTimer();
  }

  /// Releases the limit timer, any capped clip, and the capture channel.
  Future<void> dispose() async {
    _cancelDurationTimer();
    _captureUserId = null;
    _cappedUserId = null;
    _limitStopInFlight = null;
    _limitClaimedBySubmit = null;
    _isStopping = false;
    final cappedPath = _cappedPath;
    _cappedPath = null;
    await deleteFileIfExists(cappedPath, log: _voiceLog);
    await _capture?.dispose();
    _capture = null;
  }

  void _cancelDurationTimer() {
    _maxDurationTimer?.cancel();
    _maxDurationTimer = null;
  }
}
