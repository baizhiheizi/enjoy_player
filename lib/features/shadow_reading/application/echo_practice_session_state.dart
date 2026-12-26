/// Immutable session state, notice values, and scored-take selection for
/// `EchoPracticeSession`.
library;

import 'package:meta/meta.dart';

import 'package:enjoy_player/core/analytics/analytics_events.dart';
import 'package:enjoy_player/core/echo/echo_region_key.dart';
import 'package:enjoy_player/core/utils/text_normalization.dart';
import 'package:enjoy_player/data/db/app_database.dart';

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

  EchoPracticeSessionState clearedTarget() => copyWith(
    clearActiveRegion: true,
    echoActive: false,
    dictate: false,
    clearSelectedTakeId: true,
    pitchContourVisible: false,
  );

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
