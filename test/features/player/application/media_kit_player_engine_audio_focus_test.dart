import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:enjoy_player/core/audio/audio_focus_coordinator.dart';
import 'package:enjoy_player/features/player/application/engines/media_kit/media_kit_player_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:media_kit/media_kit.dart' as mk;

final class _FakeAudioSession implements AudioSessionAdapter {
  final interruptionsController =
      StreamController<AudioInterruptionEvent>.broadcast();
  final noisyController = StreamController<void>.broadcast();
  final events = <String>[];

  @override
  Future<void> configurePlayback() async => events.add('configurePlayback');

  @override
  Future<void> configureRecording() async => events.add('configureRecording');

  @override
  Future<bool> setActive(bool active) async {
    events.add('setActive($active)');
    return true;
  }

  @override
  Stream<AudioInterruptionEvent> get interruptions =>
      interruptionsController.stream;

  @override
  Stream<void> get becomingNoisy => noisyController.stream;

  @override
  Future<void> dispose() async {}

  Future<void> close() async {
    await interruptionsController.close();
    await noisyController.close();
  }
}

final class _FakeMkPlayer implements mk.Player {
  _FakeMkPlayer() {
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
  int playCalls = 0;
  int pauseCalls = 0;

  @override
  mk.PlayerState get state => mk.PlayerState(playing: _playing);

  @override
  late final mk.PlayerStream stream;

  @override
  Future<void> play() async {
    playCalls++;
    _playing = true;
    playingController.add(true);
  }

  @override
  Future<void> pause() async {
    pauseCalls++;
    _playing = false;
    playingController.add(false);
  }

  @override
  Future<void> stop() async {
    _playing = false;
    playingController.add(false);
  }

  @override
  Future<void> dispose() async {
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

void main() {
  test(
    'calls ensureInitialized lazily before creating player and coordinates audio focus',
    () async {
      final session = _FakeAudioSession();
      final coordinator = AudioFocusCoordinator(sessionAdapter: session);
      addTearDown(() async {
        await coordinator.dispose();
        await session.close();
      });

      final events = <String>[];
      final fakePlayer = _FakeMkPlayer();
      final engine = MediaKitPlayerEngine(
        audioFocus: coordinator,
        ensureInitialized: () => events.add('init'),
        playerFactory: () {
          events.add('create');
          return fakePlayer;
        },
      );
      addTearDown(engine.dispose);

      expect(events, isEmpty);

      var previewPauses = 0;
      coordinator.registerPreview(
        Object(),
        AudioFocusClientCallbacks(pause: () => previewPauses++),
      );

      await engine.play();
      expect(events, ['init', 'create']);
      expect(previewPauses, 1);
      expect(fakePlayer.playCalls, 1);

      await coordinator.beginCapture(Object());
      expect(fakePlayer.pauseCalls, 1);
    },
  );
}
