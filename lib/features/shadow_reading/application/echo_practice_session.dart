/// Application-layer session state and capture/take orchestration for Echo
/// and Dictate practice.
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:meta/meta.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:enjoy_player/core/analytics/analytics_events.dart';
import 'package:enjoy_player/core/analytics/analytics_provider.dart';
import 'package:enjoy_player/core/audio/mic_capture_session.dart';
import 'package:enjoy_player/core/audio/recording_preview_player_provider.dart';
import 'package:enjoy_player/core/echo/echo_region_key.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/riverpod/async_value_x.dart';
import 'package:enjoy_player/core/utils/text_normalization.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/features/dictation/application/dictation_providers.dart';
import 'package:enjoy_player/features/player/application/echo_mode_provider.dart';
import 'package:enjoy_player/features/player/application/media_analysis_input_provider.dart';
import 'package:enjoy_player/features/player/application/player_controller.dart';
import 'package:enjoy_player/features/shadow_reading/application/recording_input_device_controller.dart';
import 'package:enjoy_player/features/shadow_reading/application/shadow_take_providers.dart';
import 'package:enjoy_player/features/shadow_reading/application/shadow_take_store.dart';

part 'echo_practice_session.g.dart';

final _log = logNamed('EchoPracticeSession');

String shortEchoSaveError(Object e) {
  final s = collapseWhitespace(e.toString());
  if (s.length <= 180) return s;
  return '${s.substring(0, 177)}…';
}

enum EchoRecordingPhase { idle, pendingPermission, recording }

enum EchoPracticeNoticeKind {
  micDenied,
  silentTake,
  fileNotFound,
  saveFailed,
  playbackFailed,
}

@immutable
class EchoPracticeNotice {
  const EchoPracticeNotice({required this.kind, this.detail});

  final EchoPracticeNoticeKind kind;
  final String? detail;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EchoPracticeNotice &&
          runtimeType == other.runtimeType &&
          kind == other.kind &&
          detail == other.detail;

  @override
  int get hashCode => Object.hash(kind, detail);
}

@immutable
class EchoPracticeSessionState {
  const EchoPracticeSessionState({
    this.activeRegion,
    this.echoActive = false,
    this.dictate = false,
    this.analyticsSurface = AnalyticsEvents.surfaceShadowReading,
    this.phase = EchoRecordingPhase.idle,
    this.selectedTakeId,
    this.pitchContourVisible = false,
    this.assessmentRequestTick = 0,
    this.feedback,
  });

  final EchoRegionKey? activeRegion;
  final bool echoActive;
  final bool dictate;
  final String analyticsSurface;
  final EchoRecordingPhase phase;
  final String? selectedTakeId;
  final bool pitchContourVisible;
  final int assessmentRequestTick;
  final ({int seq, EchoPracticeNotice notice})? feedback;

  bool get isRecordingActive => phase != EchoRecordingPhase.idle;

  EchoPracticeSessionState copyWith({
    EchoRegionKey? activeRegion,
    bool clearActiveRegion = false,
    bool? echoActive,
    bool? dictate,
    String? analyticsSurface,
    EchoRecordingPhase? phase,
    String? selectedTakeId,
    bool clearSelectedTakeId = false,
    bool? pitchContourVisible,
    int? assessmentRequestTick,
    ({int seq, EchoPracticeNotice notice})? feedback,
    bool clearFeedback = false,
  }) {
    return EchoPracticeSessionState(
      activeRegion: clearActiveRegion
          ? null
          : (activeRegion ?? this.activeRegion),
      echoActive: echoActive ?? this.echoActive,
      dictate: dictate ?? this.dictate,
      analyticsSurface: analyticsSurface ?? this.analyticsSurface,
      phase: phase ?? this.phase,
      selectedTakeId: clearSelectedTakeId
          ? null
          : (selectedTakeId ?? this.selectedTakeId),
      pitchContourVisible: pitchContourVisible ?? this.pitchContourVisible,
      assessmentRequestTick:
          assessmentRequestTick ?? this.assessmentRequestTick,
      feedback: clearFeedback ? null : (feedback ?? this.feedback),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EchoPracticeSessionState &&
          runtimeType == other.runtimeType &&
          activeRegion == other.activeRegion &&
          echoActive == other.echoActive &&
          dictate == other.dictate &&
          analyticsSurface == other.analyticsSurface &&
          phase == other.phase &&
          selectedTakeId == other.selectedTakeId &&
          pitchContourVisible == other.pitchContourVisible &&
          assessmentRequestTick == other.assessmentRequestTick &&
          feedback == other.feedback;

  @override
  int get hashCode => Object.hash(
    activeRegion,
    echoActive,
    dictate,
    analyticsSurface,
    phase,
    selectedTakeId,
    pitchContourVisible,
    assessmentRequestTick,
    feedback,
  );
}

@Riverpod(keepAlive: true)
class EchoPracticeSession extends _$EchoPracticeSession {
  ShadowTakeStore? _takeStoreInstance;
  Object? _boundToken;
  bool _keepAliveWithPlayerEcho = false;
  int _recordingOpGen = 0;
  int _noticeSeq = 0;
  int _consumedAssessmentTick = 0;
  int _consumedFeedbackSeq = 0;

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
      final store = _takeStoreInstance;
      _takeStoreInstance = null;
      if (store != null) {
        unawaited(store.dispose());
      }
    });
    _consumedAssessmentTick = 0;
    return const EchoPracticeSessionState();
  }

  ShadowTakeStore get _takeStore =>
      _takeStoreInstance ??= ref.read(shadowTakeStoreFactoryProvider)();

  Future<void> _disposeTakeStoreOnFactoryChange() async {
    if (!ref.mounted) return;
    ++_recordingOpGen;
    _activeTake = null;
    state = state.copyWith(phase: EchoRecordingPhase.idle);
    final store = _takeStoreInstance;
    _takeStoreInstance = null;
    if (store != null) {
      await store.dispose();
    }
  }

  Future<void> _deactivatePlayerTarget() async {
    if (!ref.mounted) return;
    _boundToken = null;
    _keepAliveWithPlayerEcho = false;
    await cancelRecording();
    if (!ref.mounted) return;
    state = state.copyWith(
      clearActiveRegion: true,
      echoActive: false,
      dictate: false,
      clearSelectedTakeId: true,
      pitchContourVisible: false,
    );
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
    state = state.copyWith(
      clearActiveRegion: true,
      echoActive: false,
      dictate: false,
      clearSelectedTakeId: true,
      pitchContourVisible: false,
    );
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
      final take = _activeTake!;
      _clearRecordingFlags();
      TakePersistResult outcome;
      try {
        outcome = await _takeStore.stopAndPersist(region: take.region);
      } catch (e) {
        if (!ref.mounted) return;
        if (e is TakeFileMissingException) {
          _emitNotice(EchoPracticeNoticeKind.fileNotFound);
        } else {
          _emitNotice(
            EchoPracticeNoticeKind.saveFailed,
            detail: shortEchoSaveError(e),
          );
        }
        return;
      }
      if (ref.mounted) {
        ref.invalidate(
          echoRegionRecordingsOnceProvider(
            EchoRegionRecordingsQuery.of(take.region),
          ),
        );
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
      ref
          .read(analyticsProvider)
          .capture(
            AnalyticsEvents.practiceSessionCompleted,
            properties: AnalyticsEvents.practiceCompleted(
              surface: take.analyticsSurface,
              durationSeconds: (outcome.row.duration / 1000).round(),
              itemsCompleted: 1,
            ),
          );
      return;
    }

    if (state.phase == EchoRecordingPhase.pendingPermission) return;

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

    final deviceState = ref.read(recordingInputDeviceCtrlProvider).valueOrNull;
    final selectedDevice = deviceState?.selectedDevice;

    try {
      final store = _takeStore;
      await store.start(device: selectedDevice);
      if (!ref.mounted ||
          opGen != _recordingOpGen ||
          state.phase != EchoRecordingPhase.pendingPermission) {
        await store.cancel();
        return;
      }
    } on MicPermissionDeniedException {
      if (!ref.mounted || opGen != _recordingOpGen) return;
      _clearRecordingFlags();
      _emitNotice(EchoPracticeNoticeKind.micDenied);
      return;
    } catch (e, st) {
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
    ref
        .read(analyticsProvider)
        .capture(
          AnalyticsEvents.practiceSessionStarted,
          properties: AnalyticsEvents.practiceStarted(
            surface: take.analyticsSurface,
            itemCount: 1,
          ),
        );
  }

  /// Discards any pending or active capture without persisting to the library.
  Future<void> cancelRecording() async {
    if (!ref.mounted) return;
    if (state.phase == EchoRecordingPhase.idle) return;
    ++_recordingOpGen;
    final wasRecording = state.phase == EchoRecordingPhase.recording;
    _clearRecordingFlags();
    if (wasRecording) {
      await _takeStore.cancel();
    }
  }

  Future<RecordingRow?> fetchSelectedTake() async {
    if (!ref.mounted) return null;
    final region = state.activeRegion;
    if (!state.echoActive || region == null) return null;
    final query = EchoRegionRecordingsQuery.of(region);
    final list = await ref.refresh(
      echoRegionRecordingsOnceProvider(query).future,
    );
    if (!ref.mounted) return null;
    return resolveSelectedTake(list, state.selectedTakeId);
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
    try {
      await ref.read(recordingPreviewPlayerProvider).playOrPauseTake(path);
    } catch (e, st) {
      _log.warning('shadow take playback failed', e, st);
      if (ref.mounted) {
        _emitNotice(EchoPracticeNoticeKind.playbackFailed);
      }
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
    final preview = ref.read(recordingPreviewPlayerProvider);
    final lp = row.localPath;
    if (lp != null && lp.isNotEmpty) {
      try {
        if (preview.loadedPath == File(lp).absolute.path) {
          await preview.stop();
        }
      } on Object catch (e, st) {
        _log.warning('preview stop before delete failed', e, st);
      }
    }
    await _takeStore.deleteTake(row);
    if (!ref.mounted) return;
    final region = state.activeRegion;
    if (region != null) {
      ref.invalidate(
        echoRegionRecordingsOnceProvider(EchoRegionRecordingsQuery.of(region)),
      );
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

/// Picks the take whose assessment drives the region's underlines: the
/// [selectedId] take when scored, otherwise the newest scored take in
/// [takes], which must be newest-first as the recording DAO returns them.
RecordingRow? scoredTakeForRegion(
  List<RecordingRow> takes,
  String? selectedId,
) {
  RecordingRow? newest;
  for (final row in takes) {
    if (row.assessmentJson?.trim().isNotEmpty != true) continue;
    if (row.id == selectedId) return row;
    newest ??= row;
  }
  return newest;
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
