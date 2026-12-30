/// Application-layer session state and capture/take orchestration for Echo
/// and Dictate practice.
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:enjoy_player/core/audio/audio_focus_coordinator.dart';
import 'package:enjoy_player/core/audio/mic_capture_session.dart';
import 'package:enjoy_player/core/audio/recording_preview_player_provider.dart';
import 'package:enjoy_player/core/echo/echo_region_key.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/features/dictation/application/dictation_providers.dart';
import 'package:enjoy_player/features/player/application/echo_mode_provider.dart';
import 'package:enjoy_player/features/player/application/media_analysis_input_provider.dart';
import 'package:enjoy_player/features/player/application/player_controller.dart';
import 'package:enjoy_player/features/shadow_reading/application/echo_practice_session_state.dart';
import 'package:enjoy_player/features/shadow_reading/application/echo_practice_take_ops.dart';
import 'package:enjoy_player/features/shadow_reading/application/recording_input_device_controller.dart';
import 'package:enjoy_player/features/shadow_reading/application/shadow_take_providers.dart';
import 'package:enjoy_player/features/shadow_reading/application/shadow_take_store.dart';

export 'package:enjoy_player/features/shadow_reading/application/echo_practice_session_state.dart';

part 'echo_practice_session.g.dart';

final _log = logNamed('EchoPracticeSession');

@Riverpod(keepAlive: true)
class EchoPracticeSession extends _$EchoPracticeSession {
  ShadowTakeStore? _takeStoreInstance;
  Object? _boundToken;
  Object? _captureFocusToken;
  AudioFocusCoordinator? _captureFocusCoordinator;
  bool _keepAliveWithPlayerEcho = false;
  int _recordingOpGen = 0;
  int _noticeSeq = 0;
  int _consumedAssessmentTick = 0;
  int _consumedFeedbackSeq = 0;
  bool _stopping = false;
  int _stopGen = 0;

  ({
    EchoRegionKey region,
    String analyticsSurface,
    Future<void> Function(EchoRegionKey, RecordingRow)? transcribe,
  })?
  _activeTake;

  @override
  EchoPracticeSessionState build() {
    ref.listen<EchoState>(echoModeProvider, (prev, next) {
      if (prev?.active == true && !next.active && _keepAliveWithPlayerEcho) {
        unawaited(_deactivatePlayerTarget());
      }
    });
    ref.listen(playerControllerProvider, (prev, next) {
      if (prev != null && next == null && _keepAliveWithPlayerEcho) {
        unawaited(_deactivatePlayerTarget());
      }
    });
    ref.listen<ShadowTakeStoreFactory>(shadowTakeStoreFactoryProvider, (
      prev,
      next,
    ) {
      if (!identical(prev, next)) {
        unawaited(_disposeTakeStoreOnFactoryChange());
      }
    });
    ref.onDispose(() {
      unawaited(_releaseCaptureFocus());
      final store = _takeStoreInstance;
      _takeStoreInstance = null;
      if (store != null) {
        unawaited(store.dispose());
      }
    });
    _consumedAssessmentTick = 0;
    _consumedFeedbackSeq = 0;
    _noticeSeq = 0;
    _stopping = false;
    _stopGen++;
    return const EchoPracticeSessionState();
  }

  ShadowTakeStore get _takeStore =>
      _takeStoreInstance ??= ref.read(shadowTakeStoreFactoryProvider)();

  Future<void> _disposeTakeStoreOnFactoryChange() async {
    if (!ref.mounted) return;
    ++_recordingOpGen;
    _activeTake = null;
    _stopping = false;
    _stopGen++;
    state = state.copyWith(phase: EchoRecordingPhase.idle);
    final store = _takeStoreInstance;
    _takeStoreInstance = null;
    if (store != null) {
      await store.dispose();
    }
    await _releaseCaptureFocus();
  }

  Future<void> _releaseCaptureToken(
    AudioFocusCoordinator coordinator,
    Object token,
  ) async {
    if (identical(_captureFocusToken, token)) {
      _captureFocusToken = null;
      _captureFocusCoordinator = null;
    }
    await coordinator.endCapture(token);
  }

  Future<void> _releaseCaptureFocus() async {
    final token = _captureFocusToken;
    final coordinator = _captureFocusCoordinator;
    _captureFocusToken = null;
    _captureFocusCoordinator = null;
    if (token != null && coordinator != null) {
      await coordinator.endCapture(token);
    }
  }

  Future<void> _deactivatePlayerTarget() async {
    if (!ref.mounted) return;
    _boundToken = null;
    _keepAliveWithPlayerEcho = false;
    await cancelRecording();
    if (!ref.mounted) return;
    state = state.clearedTarget();
  }

  /// Binds an active practice surface ([token]) to [region].
  void bindTarget({
    required Object token,
    required EchoRegionKey region,
    bool echoActive = true,
    required bool dictate,
    required String analyticsSurface,
    required bool keepAliveWithPlayerEcho,
  }) {
    if (!ref.mounted) return;
    final prevRegion = state.activeRegion;
    final windowChanged =
        prevRegion != null &&
        EchoRegionRecordingsQuery.of(prevRegion) !=
            EchoRegionRecordingsQuery.of(region);
    _boundToken = token;
    _keepAliveWithPlayerEcho = keepAliveWithPlayerEcho;
    state = state.copyWith(
      activeRegion: region,
      echoActive: echoActive,
      dictate: dictate,
      analyticsSurface: analyticsSurface,
      clearSelectedTakeId: windowChanged,
    );
  }

  /// Releases [token] when its mounted surface disposes. Preserves an active
  /// player-echo target while global echo mode and a player session remain open.
  Future<void> releaseTarget(Object token) async {
    if (!ref.mounted) return;
    if (!identical(_boundToken, token)) return;
    final preservePlayerSession =
        _keepAliveWithPlayerEcho &&
        ref.read(echoModeProvider).active &&
        ref.read(playerControllerProvider) != null;
    _boundToken = null;
    if (preservePlayerSession) return;
    _keepAliveWithPlayerEcho = false;
    await cancelRecording();
    if (!ref.mounted || _boundToken != null) return;
    state = state.clearedTarget();
  }

  void _emitNotice(EchoPracticeNoticeKind kind, {String? detail}) {
    if (!ref.mounted) return;
    state = state.copyWith(
      feedback: (
        seq: ++_noticeSeq,
        notice: EchoPracticeNotice(kind: kind, detail: detail),
      ),
    );
  }

  void _clearRecordingFlags() {
    _activeTake = null;
    if (!ref.mounted) return;
    state = state.copyWith(phase: EchoRecordingPhase.idle);
  }

  Future<void> toggleRecording() async {
    if (!ref.mounted) return;
    final region = state.activeRegion;
    if (!state.echoActive || region == null) return;

    if (state.phase == EchoRecordingPhase.recording) {
      return _stopRecording();
    }

    if (state.phase == EchoRecordingPhase.pendingPermission || _stopping) {
      return;
    }

    return _startRecording(region);
  }

  Future<void> _stopRecording() async {
    final take = _activeTake;
    if (take == null || _stopping) return;
    _stopping = true;
    final stopGen = ++_stopGen;
    _clearRecordingFlags();
    TakePersistResult outcome;
    try {
      outcome = await _takeStore.stopAndPersist(region: take.region);
    } catch (e) {
      if (!ref.mounted) return;
      final notice = echoTakeStopErrorNotice(e);
      _emitNotice(notice.kind, detail: notice.detail);
      return;
    } finally {
      await _releaseCaptureFocus();
      if (stopGen == _stopGen) {
        _stopping = false;
      }
    }
    if (ref.mounted) {
      invalidateEchoRegionRecordings(ref, take.region);
    }
    final transcribe = take.transcribe;
    if (transcribe != null) {
      unawaited(transcribe(take.region, outcome.row));
    }
    if (!ref.mounted) return;
    if (outcome.looksSilent) {
      _emitNotice(EchoPracticeNoticeKind.silentTake);
    }
    if (state.activeRegion == take.region) {
      selectTake(outcome.row.id);
    }
    captureEchoPracticeCompleted(
      ref,
      surface: take.analyticsSurface,
      durationMs: outcome.row.duration,
    );
  }

  Future<void> _startRecording(EchoRegionKey region) async {
    final opGen = ++_recordingOpGen;
    final take = (
      region: region,
      analyticsSurface: state.analyticsSurface,
      transcribe: state.dictate
          ? ref.read(dictationVoiceTakeDispatcherProvider)
          : null,
    );

    await ref.read(mediaAnalysisInputProvider(take.region.targetId).future);
    if (!ref.mounted ||
        opGen != _recordingOpGen ||
        state.activeRegion != region) {
      return;
    }

    state = state.copyWith(phase: EchoRecordingPhase.pendingPermission);

    await ref.read(recordingInputDeviceCtrlProvider.notifier).refresh();
    if (!ref.mounted ||
        opGen != _recordingOpGen ||
        state.phase != EchoRecordingPhase.pendingPermission) {
      return;
    }

    final deviceState = ref.read(recordingInputDeviceCtrlProvider).value;
    final selectedDevice = deviceState?.selectedDevice;

    final focusCoordinator = ref.read(audioFocusCoordinatorProvider);
    final captureToken = Object();
    _captureFocusCoordinator = focusCoordinator;
    _captureFocusToken = captureToken;
    final granted = await focusCoordinator.beginCapture(captureToken);
    if (!granted ||
        !ref.mounted ||
        opGen != _recordingOpGen ||
        state.phase != EchoRecordingPhase.pendingPermission) {
      await _releaseCaptureToken(focusCoordinator, captureToken);
      if (!granted && ref.mounted && opGen == _recordingOpGen) {
        _clearRecordingFlags();
      }
      return;
    }

    try {
      final store = _takeStore;
      await store.start(device: selectedDevice);
      if (!ref.mounted ||
          opGen != _recordingOpGen ||
          state.phase != EchoRecordingPhase.pendingPermission) {
        await store.cancel();
        await _releaseCaptureToken(focusCoordinator, captureToken);
        return;
      }
    } on MicPermissionDeniedException {
      await _releaseCaptureToken(focusCoordinator, captureToken);
      if (!ref.mounted || opGen != _recordingOpGen) return;
      _clearRecordingFlags();
      _emitNotice(EchoPracticeNoticeKind.micDenied);
      return;
    } catch (e, st) {
      await _releaseCaptureToken(focusCoordinator, captureToken);
      _log.warning('take start failed', e, st);
      if (!ref.mounted || opGen != _recordingOpGen) return;
      _clearRecordingFlags();
      _emitNotice(
        EchoPracticeNoticeKind.saveFailed,
        detail: shortEchoSaveError(e),
      );
      return;
    }

    _log.fine(
      'take start device="${selectedDevice?.label ?? "<os-default>"}"'
      '${deviceState?.autoPicked == false ? " (user)" : " (auto)"}',
    );
    _activeTake = take;
    state = state.copyWith(
      phase: EchoRecordingPhase.recording,
      pitchContourVisible: false,
    );
    captureEchoPracticeStarted(ref, surface: take.analyticsSurface);
  }

  /// Discards any pending or active capture without persisting to the library.
  Future<void> cancelRecording() async {
    if (!ref.mounted) return;
    if (state.phase == EchoRecordingPhase.idle) return;
    ++_recordingOpGen;
    final wasRecording = state.phase == EchoRecordingPhase.recording;
    final coordinator = _captureFocusCoordinator;
    final token = _captureFocusToken;
    _captureFocusToken = null;
    _captureFocusCoordinator = null;
    _clearRecordingFlags();
    try {
      if (wasRecording) {
        await _takeStore.cancel();
      }
    } finally {
      if (token != null && coordinator != null) {
        await coordinator.endCapture(token);
      }
    }
  }

  Future<RecordingRow?> fetchSelectedTake() async {
    if (!ref.mounted) return null;
    final region = state.activeRegion;
    if (!state.echoActive || region == null) return null;
    return fetchSelectedEchoTake(
      ref,
      region: region,
      readSelectedTakeId: () => state.selectedTakeId,
    );
  }

  Future<void> playOrPauseSelectedTake() async {
    final sel = await fetchSelectedTake();
    final path = sel?.localPath;
    if (path != null && path.isNotEmpty) {
      await playOrPauseTake(path);
    }
  }

  Future<void> playOrPauseTake(String path) async {
    if (!ref.mounted) return;
    final ok = await playOrPauseEchoTake(ref, path, log: _log);
    if (!ok && ref.mounted) {
      _emitNotice(EchoPracticeNoticeKind.playbackFailed);
    }
  }

  Future<void> chooseTake(String id) async {
    if (!ref.mounted) return;
    await ref.read(recordingPreviewPlayerProvider).stop();
    if (!ref.mounted) return;
    selectTake(id);
  }

  Future<void> deleteTake(RecordingRow row) async {
    if (!ref.mounted) return;
    await deleteEchoTake(ref, takeStore: _takeStore, row: row, log: _log);
    if (!ref.mounted) return;
    final region = state.activeRegion;
    if (region != null) {
      invalidateEchoRegionRecordings(ref, region);
    }
    selectTake(null);
  }

  void selectTake(String? id) {
    if (!ref.mounted) return;
    if (state.selectedTakeId != id) {
      state = state.copyWith(
        selectedTakeId: id,
        clearSelectedTakeId: id == null,
      );
    }
  }

  void togglePitchContour() {
    if (!ref.mounted) return;
    state = state.copyWith(pitchContourVisible: !state.pitchContourVisible);
  }

  void hidePitchContour() {
    if (!ref.mounted) return;
    if (state.pitchContourVisible) {
      state = state.copyWith(pitchContourVisible: false);
    }
  }

  void requestAssessment() {
    if (!ref.mounted) return;
    if (!state.echoActive || state.activeRegion == null) return;
    state = state.copyWith(
      assessmentRequestTick: state.assessmentRequestTick + 1,
    );
  }

  bool _canConsumeSignal(
    int seq,
    int current,
    int lastConsumed,
    Object? token,
  ) {
    if (!ref.mounted) return false;
    if (seq <= 0 || seq != current || seq <= lastConsumed) return false;
    if (token != null &&
        _boundToken != null &&
        !identical(_boundToken, token)) {
      return false;
    }
    return true;
  }

  /// Claims [tick] once for the active target (or any consumer when [token] is omitted).
  bool consumeAssessmentTick(int tick, {Object? token}) {
    if (!_canConsumeSignal(
      tick,
      state.assessmentRequestTick,
      _consumedAssessmentTick,
      token,
    )) {
      return false;
    }
    _consumedAssessmentTick = tick;
    return true;
  }

  /// Claims notice [seq] once for the active target (or fallback consumer when [token] is omitted).
  bool consumeFeedback(int seq, {Object? token}) {
    if (!_canConsumeSignal(
      seq,
      state.feedback?.seq ?? 0,
      _consumedFeedbackSeq,
      token,
    )) {
      return false;
    }
    _consumedFeedbackSeq = seq;
    return true;
  }
}

@riverpod
({String id, String assessmentJson})? scoredRegionTake(
  Ref ref,
  EchoRegionKey region,
) {
  final selected = ref.watch(
    echoPracticeSessionProvider.select(
      (s) => s.activeRegion == region ? s.selectedTakeId : null,
    ),
  );
  final takes = ref
      .watch(
        echoRegionRecordingsStreamProvider(
          EchoRegionRecordingsQuery.of(region),
        ),
      )
      .value;
  if (takes == null) return null;
  final row = scoredTakeForRegion(takes, selected);
  return row == null ? null : (id: row.id, assessmentJson: row.assessmentJson!);
}
