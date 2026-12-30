import 'dart:async';
import 'dart:io';

import 'package:enjoy_player/core/audio/recording_preview_player.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:media_kit/media_kit.dart' as mk;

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
  int openCalls = 0;
  int playCalls = 0;
  int pauseCalls = 0;
  int stopCalls = 0;
  int disposeCalls = 0;

  @override
  mk.PlayerState get state => mk.PlayerState(playing: _playing);

  @override
  late final mk.PlayerStream stream;

  @override
  Future<void> open(mk.Playable playable, {bool play = true}) async {
    openCalls++;
  }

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
    stopCalls++;
    _playing = false;
    playingController.add(false);
  }

  void emitCompleted() {
    _playing = false;
    playingController.add(false);
    completedController.add(true);
  }

  @override
  Future<void> dispose() async {
    disposeCalls++;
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
    'allocates lazily after init and releases after idle timeout on stop/complete',
    () async {
      final events = <String>[];
      final created = <_FakeMkPlayer>[];
      final player = RecordingPreviewPlayer(
        idleTimeout: const Duration(milliseconds: 80),
        ensureInitialized: () => events.add('init'),
        playerFactory: () {
          events.add('create');
          final fake = _FakeMkPlayer();
          created.add(fake);
          return fake;
        },
      );

      expect(events, isEmpty);
      expect(player.hasNativePlayer, isFalse);

      final playingEmissions = <bool>[];
      var completedCount = 0;
      final playingSub = player.playing.listen(playingEmissions.add);
      final completedSub = player.completed.listen((_) => completedCount++);
      addTearDown(() async {
        await playingSub.cancel();
        await completedSub.cancel();
        await player.dispose();
      });

      await player.playUrl('https://cdn.example/one.mp3');
      expect(events, ['init', 'create']);
      expect(player.hasNativePlayer, isTrue);
      expect(created, hasLength(1));

      await Future<void>.delayed(const Duration(milliseconds: 140));
      expect(player.hasNativePlayer, isTrue);
      expect(created.first.disposeCalls, 0);

      await player.pause();
      await Future<void>.delayed(const Duration(milliseconds: 140));
      expect(player.hasNativePlayer, isTrue);
      expect(created.first.disposeCalls, 0);

      await player.resume();
      await player.stop();
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(player.hasNativePlayer, isTrue);

      await Future<void>.delayed(const Duration(milliseconds: 120));
      expect(player.hasNativePlayer, isFalse);
      expect(created.first.disposeCalls, 1);

      await player.playUrl('https://cdn.example/two.mp3');
      expect(created, hasLength(2));
      expect(player.hasNativePlayer, isTrue);

      created.last.emitCompleted();
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(completedCount, 1);
      expect(playingEmissions, isNotEmpty);

      await Future<void>.delayed(const Duration(milliseconds: 140));
      expect(player.hasNativePlayer, isFalse);
      expect(created.last.disposeCalls, 1);
    },
  );

  test('missing file fails before allocating native player', () async {
    var createCalls = 0;
    final player = RecordingPreviewPlayer(
      idleTimeout: const Duration(milliseconds: 80),
      ensureInitialized: () {},
      playerFactory: () {
        createCalls++;
        return _FakeMkPlayer();
      },
    );
    addTearDown(player.dispose);

    await expectLater(
      player.play(
        '${Directory.systemTemp.path}/definitely_missing_take_abc.wav',
      ),
      throwsA(isA<StateError>()),
    );
    expect(createCalls, 0);
    expect(player.hasNativePlayer, isFalse);
  });

  test('new play cancels armed idle timer', () async {
    var createCalls = 0;
    final created = <_FakeMkPlayer>[];
    final player = RecordingPreviewPlayer(
      idleTimeout: const Duration(milliseconds: 120),
      ensureInitialized: () {},
      playerFactory: () {
        createCalls++;
        final fake = _FakeMkPlayer();
        created.add(fake);
        return fake;
      },
    );

    await player.playUrl('https://cdn.example/a.mp3');
    await player.stop();
    await Future<void>.delayed(const Duration(milliseconds: 70));
    await player.playUrl('https://cdn.example/b.mp3');
    await Future<void>.delayed(const Duration(milliseconds: 80));

    expect(createCalls, 1);
    expect(player.hasNativePlayer, isTrue);

    await player.dispose();
    expect(created.single.disposeCalls, 1);
  });
}
