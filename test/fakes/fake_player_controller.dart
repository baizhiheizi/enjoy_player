import 'package:enjoy_player/features/player/application/player_controller.dart';
import 'package:enjoy_player/features/player/domain/echo_window.dart';
import 'package:enjoy_player/features/player/domain/playback_session.dart';

/// Stub [PlayerController] tracking playback actions without a media engine.
class FakePlayerController extends PlayerController {
  FakePlayerController({this._sessionOverride});

  PlaybackSession? _sessionOverride;
  int _togglePlayCalls = 0;
  int _playCalls = 0;
  int _clearCalls = 0;
  int _abandonPendingOpenCalls = 0;
  final List<Duration> _seekToCalls = <Duration>[];

  int togglePlayCalls() => _togglePlayCalls;
  int playCalls() => _playCalls;
  int clearCalls() => _clearCalls;
  int abandonPendingOpenCalls() => _abandonPendingOpenCalls;
  List<Duration> seekToCalls() => _seekToCalls;

  @override
  PlaybackSession? build() => _sessionOverride;

  void setSessionOverride(PlaybackSession? next) {
    _sessionOverride = next;
  }

  void setSession(PlaybackSession? next) {
    _sessionOverride = next;
    state = next;
  }

  @override
  Future<void> togglePlay() async {
    _togglePlayCalls++;
  }

  @override
  Future<void> play() async {
    _playCalls++;
  }

  @override
  Future<void> seekTo(
    Duration target, {
    EchoWindow? echoWindowForSeekClamp,
  }) async {
    _seekToCalls.add(target);
  }

  @override
  Future<void> clear({bool keepVideoSurface = false}) async {
    _clearCalls++;
    _sessionOverride = null;
    state = null;
  }

  @override
  void abandonPendingOpen() {
    _abandonPendingOpenCalls++;
  }
}
