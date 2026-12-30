import 'package:enjoy_player/features/player/application/player_controller.dart';
import 'package:enjoy_player/features/player/domain/echo_window.dart';
import 'package:enjoy_player/features/player/domain/playback_session.dart';

/// Stub [PlayerController] tracking playback actions without a media engine.
class FakePlayerController extends PlayerController {
  FakePlayerController({this.sessionOverride});

  PlaybackSession? sessionOverride;
  int togglePlayCalls = 0;
  int playCalls = 0;
  int clearCalls = 0;
  int abandonPendingOpenCalls = 0;
  final List<Duration> seekToCalls = <Duration>[];

  @override
  PlaybackSession? build() => sessionOverride;

  void setSession(PlaybackSession? next) {
    sessionOverride = next;
    state = next;
  }

  @override
  Future<void> togglePlay() async {
    togglePlayCalls++;
  }

  @override
  Future<void> play() async {
    playCalls++;
  }

  @override
  Future<void> seekTo(
    Duration target, {
    EchoWindow? echoWindowForSeekClamp,
  }) async {
    seekToCalls.add(target);
  }

  @override
  Future<void> clear({bool keepVideoSurface = false}) async {
    clearCalls++;
    sessionOverride = null;
    state = null;
  }

  @override
  void abandonPendingOpen() {
    abandonPendingOpenCalls++;
  }
}
