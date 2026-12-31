import 'package:enjoy_player/features/shadow_reading/application/echo_practice_session.dart';

/// Recording [EchoPracticeSession] double with controllable initial state.
class FakeEchoPracticeSession extends EchoPracticeSession {
  FakeEchoPracticeSession({EchoPracticeSessionState? initial})
    : _seed = initial ?? const EchoPracticeSessionState();

  final EchoPracticeSessionState _seed;

  int toggleRecordingCalls = 0;
  int playOrPauseSelectedCalls = 0;
  int togglePitchContourCalls = 0;
  int requestAssessmentCalls = 0;
  int cancelRecordingCalls = 0;

  @override
  EchoPracticeSessionState build() => _seed;

  void setRecordingActive(bool active) {
    state = state.copyWith(
      phase: active ? EchoRecordingPhase.recording : EchoRecordingPhase.idle,
    );
  }

  @override
  Future<void> toggleRecording() async {
    toggleRecordingCalls++;
  }

  @override
  Future<void> playOrPauseSelectedTake() async {
    playOrPauseSelectedCalls++;
  }

  @override
  void togglePitchContour() {
    togglePitchContourCalls++;
  }

  @override
  void requestAssessment() {
    requestAssessmentCalls++;
  }

  @override
  Future<void> cancelRecording() async {
    cancelRecordingCalls++;
    state = state.copyWith(phase: EchoRecordingPhase.idle);
  }
}
