import 'dart:async';

import 'package:enjoy_player/core/media/playable_source.dart';
import 'package:enjoy_player/data/files/security_scoped_bookmark.dart';
import 'package:enjoy_player/features/player/application/engines/media_kit/media_kit_player_engine.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:media_kit/media_kit.dart' as mk;

class _ControllablePlayer implements mk.Player {
  _ControllablePlayer({Duration initialDuration = Duration.zero})
    : state = mk.PlayerState(duration: initialDuration) {
    stream = _makeStream(
      position: positionController.stream,
      duration: durationController.stream,
      playing: playingController.stream,
      buffering: bufferingController.stream,
      completed: completedController.stream,
    );
  }

  final StreamController<Duration> positionController =
      StreamController<Duration>.broadcast();
  final StreamController<Duration> durationController =
      StreamController<Duration>.broadcast();
  final StreamController<bool> playingController =
      StreamController<bool>.broadcast();
  final StreamController<bool> bufferingController =
      StreamController<bool>.broadcast();
  final StreamController<bool> completedController =
      StreamController<bool>.broadcast();

  @override
  final mk.PlayerState state;

  @override
  late final mk.PlayerStream stream;

  int openCalls = 0;
  final List<String> openedUris = [];
  int disposeCalls = 0;

  @override
  Future<void> open(mk.Playable playable, {bool play = true}) async {
    openCalls++;
    if (playable is mk.Media) {
      openedUris.add(playable.uri);
    }
  }

  @override
  Future<void> dispose() async {
    disposeCalls++;
    await Future.wait([
      positionController.close(),
      durationController.close(),
      playingController.close(),
      bufferingController.close(),
      completedController.close(),
    ]);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

mk.PlayerStream _makeStream({
  required Stream<Duration> position,
  required Stream<Duration> duration,
  required Stream<bool> playing,
  required Stream<bool> buffering,
  required Stream<bool> completed,
}) {
  return mk.PlayerStream(
    const Stream.empty(),
    playing,
    completed,
    position,
    duration,
    const Stream.empty(),
    const Stream.empty(),
    const Stream.empty(),
    buffering,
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'streams subscribed before open stay live and forward events, errors, and done',
    () async {
      late _ControllablePlayer player;
      var factoryCalls = 0;
      final engine = MediaKitPlayerEngine(
        playerFactory: () {
          factoryCalls++;
          player = _ControllablePlayer(
            initialDuration: const Duration(seconds: 42),
          );
          return player;
        },
      );

      final positions = <Duration>[];
      final durations = <Duration>[];
      final playing = <bool>[];
      final buffering = <bool>[];
      var completedCount = 0;
      final errors = <Object>[];
      var doneCount = 0;

      final subs = [
        engine.position.listen(
          positions.add,
          onError: errors.add,
          onDone: () => doneCount++,
        ),
        engine.duration.listen(durations.add, onDone: () => doneCount++),
        engine.playing.listen(playing.add, onDone: () => doneCount++),
        engine.buffering.listen(buffering.add, onDone: () => doneCount++),
        engine.completed.listen(
          (_) => completedCount++,
          onDone: () => doneCount++,
        ),
      ];
      addTearDown(() async {
        for (final sub in subs) {
          await sub.cancel();
        }
      });

      await pumpEventQueue();
      expect(factoryCalls, 0);
      expect(doneCount, 0);

      await engine.open(const LocalFilePlayableSource('file:///tmp/demo.mp4'));
      expect(factoryCalls, 1);
      expect(player.openCalls, 1);

      final seededDurations = <Duration>[];
      final seededSub = engine.duration.listen(seededDurations.add);
      addTearDown(seededSub.cancel);

      player.positionController.add(const Duration(seconds: 5));
      player.positionController.addError(StateError('pos error'));
      player.durationController.add(const Duration(seconds: 60));
      player.playingController.add(true);
      player.bufferingController.add(true);
      player.completedController.add(false);
      player.completedController.add(true);
      player.completedController.add(false);
      await pumpEventQueue();

      expect(positions, [const Duration(seconds: 5)]);
      expect(errors, hasLength(1));
      expect(errors.single, isA<StateError>());
      expect(durations, [const Duration(seconds: 60)]);
      expect(seededDurations, [
        const Duration(seconds: 42),
        const Duration(seconds: 60),
      ]);
      expect(playing, [true]);
      expect(buffering, [true]);
      expect(completedCount, 1);
      expect(doneCount, 0);

      await player.positionController.close();
      await pumpEventQueue();
      expect(doneCount, 1);

      await engine.dispose();
      await engine.dispose();
      await pumpEventQueue();
      expect(player.disposeCalls, 1);
      expect(doneCount, 5);
    },
  );

  test(
    'dispose before open closes streams, avoids allocation, and is idempotent',
    () async {
      var factoryCalls = 0;
      final engine = MediaKitPlayerEngine(
        playerFactory: () {
          factoryCalls++;
          return _ControllablePlayer();
        },
      );

      var doneCount = 0;
      final subs = [
        engine.position.listen((_) {}, onDone: () => doneCount++),
        engine.duration.listen((_) {}, onDone: () => doneCount++),
        engine.playing.listen((_) {}, onDone: () => doneCount++),
        engine.buffering.listen((_) {}, onDone: () => doneCount++),
        engine.completed.listen((_) {}, onDone: () => doneCount++),
      ];
      addTearDown(() async {
        for (final sub in subs) {
          await sub.cancel();
        }
      });

      await pumpEventQueue();
      expect(doneCount, 0);

      await engine.dispose();
      await engine.dispose();
      await pumpEventQueue();

      expect(doneCount, 5);
      expect(factoryCalls, 0);

      await engine.open(const LocalFilePlayableSource('file:///tmp/demo.mp4'));
      await engine.stop();
      await engine.seek(const Duration(seconds: 1));
      await engine.pause();
      expect(() => engine.player, throwsStateError);
      expect(() => engine.videoController, throwsStateError);
      expect(factoryCalls, 0);
    },
  );

  test(
    'superseding open and dispose during delayed bookmark release keep only latest open and release every token once',
    () async {
      final released = <int>[];
      final firstReleaseStarted = Completer<void>();
      final firstReleaseGate = Completer<void>();
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final channel = MethodChannel(SecurityScopedBookmarkChannel.channelName);
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'releaseBookmark') {
          final token =
              (call.arguments as Map<Object?, Object?>)['token']! as int;
          released.add(token);
          if (token == 101) {
            firstReleaseStarted.complete();
            await firstReleaseGate.future;
          }
        }
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      late _ControllablePlayer player;
      var factoryCalls = 0;
      final engine = MediaKitPlayerEngine(
        playerFactory: () {
          factoryCalls++;
          player = _ControllablePlayer();
          return player;
        },
      );

      await engine.open(
        const LocalFilePlayableSource('file:///tmp/first.mp4', scopeToken: 101),
      );

      final secondOpen = engine.open(
        const LocalFilePlayableSource(
          'file:///tmp/second.mp4',
          scopeToken: 202,
        ),
      );
      await firstReleaseStarted.future;

      await engine.open(
        const LocalFilePlayableSource('file:///tmp/third.mp4', scopeToken: 303),
      );
      firstReleaseGate.complete();
      await secondOpen;

      await engine.dispose();

      await engine.open(
        const LocalFilePlayableSource(
          'file:///tmp/fourth.mp4',
          scopeToken: 404,
        ),
      );

      expect(player.openedUris, ['/tmp/first.mp4', '/tmp/third.mp4']);
      expect(released, [101, 202, 303, 404]);
      expect(factoryCalls, 1);
    },
  );
}
