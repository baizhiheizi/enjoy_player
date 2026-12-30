import 'package:enjoy_player/features/player/application/player_interactions.dart';

/// Recording [PlayerInteractions] double for hotkey and UI wiring tests.
class FakePlayerInteractions extends PlayerInteractions {
  FakePlayerInteractions(super.ref);

  int prevLineCalls = 0;
  int nextLineCalls = 0;
  int replayLineCalls = 0;
  int toggleEchoCalls = 0;
  int toggleBlurCalls = 0;
  int expandEchoBackwardCalls = 0;
  int expandEchoForwardCalls = 0;
  int shrinkEchoBackwardCalls = 0;
  int shrinkEchoForwardCalls = 0;

  @override
  Future<void> prevLine() async {
    prevLineCalls++;
  }

  @override
  Future<void> nextLine() async {
    nextLineCalls++;
  }

  @override
  Future<void> replayLine() async {
    replayLineCalls++;
  }

  @override
  Future<void> toggleEcho() async {
    toggleEchoCalls++;
  }

  @override
  Future<void> toggleBlur() async {
    toggleBlurCalls++;
  }

  @override
  Future<void> expandEchoBackward() async {
    expandEchoBackwardCalls++;
  }

  @override
  Future<void> expandEchoForward() async {
    expandEchoForwardCalls++;
  }

  @override
  Future<void> shrinkEchoBackward() async {
    shrinkEchoBackwardCalls++;
  }

  @override
  Future<void> shrinkEchoForward() async {
    shrinkEchoForwardCalls++;
  }
}
