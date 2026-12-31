import 'package:enjoy_player/features/shadow_reading/application/echo_practice_session.dart';

/// Recording [EchoPracticeSession] double with controllable initial state.
class FakeEchoPracticeSession extends EchoPracticeSession {
  FakeEchoPracticeSession({EchoPracticeSessionState? initial})
    : _seed = initial ?? const EchoPracticeSessionState();

  final EchoPracticeSessionState _seed;

  int _toggleRecordingCalls = 0;
  int _playOrPauseSelectedCalls = 0;
  int _togglePitchContourCalls = 0;
  int _requestAssessmentCalls = 0;
  int _cancelRecordingCalls = 0;

  int toggleRecordingCalls() => _toggleRecordingCalls;
  int playOrPauseSelectedCalls() => _playOrPauseSelectedCalls;
  int togglePitchContourCalls() => _togglePitchContourCalls;
  int requestAssessmentCalls() => _requestAssessmentCalls;
  int cancelRecordingCalls() => _cancelRecordingCalls;

  @override
  EchoPracticeSessionState build() => _seed;

  void setRecordingActive(bool active) {
    state = state.copyWith(
      phase: active ? EchoRecordingPhase.recording : EchoRecordingPhase.idle,
    );
  }

  @override
  Future<void> toggleRecording() async {
    _toggleRecordingCalls++;
  }

  @override
  Future<void> playOrPauseSelectedTake() async {
    _playOrPauseSelectedCalls++;
  }

  @override
  void togglePitchContour() {
    _togglePitchContourCalls++;
  }

  @override
  void requestAssessment() {
    _requestAssessmentCalls++;
  }

  @override
  Future<void> cancelRecording() async {
    _cancelRecordingCalls++;
    state = state.copyWith(phase: EchoRecordingPhase.idle);
  }
}
