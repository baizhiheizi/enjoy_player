import 'dart:async';
import 'dart:io';

import 'package:audio_session/audio_session.dart';
import 'package:enjoy_player/core/audio/audio_focus_coordinator.dart';
import 'package:enjoy_player/features/craft/application/craft_preview_controller.dart';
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
  Future<void> dispose() async {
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
  int pauseCalls = 0;

  @override
  mk.PlayerState get state => mk.PlayerState(playing: _playing);

  @override
  late final mk.PlayerStream stream;

  @override
  Future<void> open(mk.Playable playable, {bool play = true}) async {}

  @override
  Future<void> play() async {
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
    'CraftPreviewController cold start bootstraps focus so capture pauses it',
    () async {
      final session = _FakeAudioSession();
      AudioFocusCoordinator.setDefaultSessionAdapterFactoryForTesting(
        () => session,
      );
      addTearDown(() async {
        await AudioFocusCoordinator.resetProcessActiveForTesting();
        AudioFocusCoordinator.setDefaultSessionAdapterFactoryForTesting(null);
      });

      final tmp = await Directory.systemTemp.createTemp('craft_focus_test_');
      final file = File('${tmp.path}/card.mp3')..writeAsBytesSync([1, 2, 3]);
      addTearDown(() async {
        if (await tmp.exists()) await tmp.delete(recursive: true);
      });

      final fakePlayer = _FakeMkPlayer();
      final controller = CraftPreviewController(
        ensureInitialized: () {},
        playerFactory: () => fakePlayer,
      );
      addTearDown(controller.dispose);

      expect(AudioFocusCoordinator.processActive, isNull);
      await controller.playFile(file.path);
      expect(AudioFocusCoordinator.processActive, isNotNull);
      expect(session.events, ['configurePlayback', 'setActive(true)']);

      await AudioFocusCoordinator.processActive!.beginCapture(Object());
      expect(fakePlayer.pauseCalls, 1);
    },
  );
}
