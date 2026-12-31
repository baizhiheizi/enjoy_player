import 'dart:async';

import 'package:media_kit/media_kit.dart' as mk;

/// Minimal controllable [mk.Player] double for audio-focus and preview tests.
final class FakeMkPlayer implements mk.Player {
  FakeMkPlayer() {
    stream = mk.PlayerStream(
      const Stream.empty(),
      playingController.stream,
      completedController.stream,
      positionController.stream,
      durationController.stream,
      const Stream.empty(),
      const Stream.empty(),
      const Stream.empty(),
      const Stream.empty(),
      const Stream.empty(),
      const Stream.empty(),
      const Stream.empty(),
      const Stream.empty(),
      const Stream.empty(),
      const Stream.empty(),
      const Stream.empty(),
      const Stream.empty(),
      const Stream.empty(),
      const Stream.empty(),
      const Stream.empty(),
      const Stream.empty(),
      const Stream.empty(),
      const Stream.empty(),
      const Stream.empty(),
      const Stream.empty(),
    );
  }

  final positionController = StreamController<Duration>.broadcast();
  final durationController = StreamController<Duration>.broadcast();
  final playingController = StreamController<bool>.broadcast();
  final completedController = StreamController<bool>.broadcast();

  bool _playing = false;
  int openCalls = 0;
  int playCalls = 0;
  int pauseCalls = 0;
  int stopCalls = 0;
  int disposeCalls = 0;
  int failPauseCount = 0;
  Completer<void>? openGate;
  Completer<void>? openEntered;
  Completer<void>? playGate;
  Completer<void>? playEntered;
  Completer<void>? stopCalled;
  Completer<void>? disposeCalled;
  Object? openError;
  Object? playError;
  bool setPlayingBeforePlayError = false;
  Object? playOrPauseError;

  @override
  mk.PlayerState get state => mk.PlayerState(playing: _playing);

  @override
  late final mk.PlayerStream stream;

  @override
  Future<void> open(mk.Playable playable, {bool play = true}) async {
    openCalls++;
    openEntered?.complete();
    final gate = openGate;
    if (gate != null) {
      openGate = null;
      await gate.future;
    }
    final err = openError;
    if (err != null) {
      openError = null;
      throw err;
    }
  }

  @override
  Future<void> play() async {
    playCalls++;
    playEntered?.complete();
    final gate = playGate;
    if (gate != null) {
      playGate = null;
      await gate.future;
    }
    final err = playError;
    if (err != null) {
      playError = null;
      if (setPlayingBeforePlayError) {
        _playing = true;
        playingController.add(true);
      }
      throw err;
    }
    _playing = true;
    playingController.add(true);
  }

  @override
  Future<void> playOrPause() async {
    final err = playOrPauseError;
    if (err != null) {
      playOrPauseError = null;
      throw err;
    }
    if (_playing) {
      await pause();
    } else {
      await play();
    }
  }

  @override
  Future<void> pause() async {
    pauseCalls++;
    if (failPauseCount > 0) {
      failPauseCount--;
      throw StateError('pause-boom');
    }
    _playing = false;
    playingController.add(false);
  }

  @override
  Future<void> stop() async {
    stopCalls++;
    _playing = false;
    playingController.add(false);
    final signal = stopCalled;
    if (signal != null && !signal.isCompleted) {
      signal.complete();
    }
  }

  void emitCompleted() {
    _playing = false;
    playingController.add(false);
    completedController.add(true);
  }

  @override
  Future<void> dispose() async {
    disposeCalls++;
    final signal = disposeCalled;
    if (signal != null && !signal.isCompleted) {
      signal.complete();
    }
    await Future.wait([
      positionController.close(),
      durationController.close(),
      playingController.close(),
      completedController.close(),
    ]);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
