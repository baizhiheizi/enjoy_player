import 'dart:async';
import 'dart:io';

import 'package:audio_session/audio_session.dart';
import 'package:enjoy_player/core/audio/audio_focus_coordinator.dart';
import 'package:enjoy_player/core/audio/recording_preview_player.dart';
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
    _playing = true;
    playingController.add(true);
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
      final firstCompleted = Completer<void>();
      final playingSub = player.playing.listen(playingEmissions.add);
      final completedSub = player.completed.listen((_) {
        completedCount++;
        if (!firstCompleted.isCompleted) firstCompleted.complete();
      });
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
      final firstDisposed = Completer<void>();
      created.first.disposeCalled = firstDisposed;
      await player.stop();
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(player.hasNativePlayer, isTrue);

      await firstDisposed.future.timeout(const Duration(seconds: 2));
      expect(player.hasNativePlayer, isFalse);
      expect(created.first.disposeCalls, 1);

      await player.playUrl('https://cdn.example/two.mp3');
      expect(created, hasLength(2));
      expect(player.hasNativePlayer, isTrue);

      final lastDisposed = Completer<void>();
      created.last.disposeCalled = lastDisposed;
      created.last.emitCompleted();
      await firstCompleted.future.timeout(const Duration(seconds: 2));
      expect(completedCount, 1);
      expect(playingEmissions, isNotEmpty);

      await lastDisposed.future.timeout(const Duration(seconds: 2));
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

  test(
    'rejects playback during capture and stops if capture starts during open',
    () async {
      final session = _FakeAudioSession();
      final coordinator = AudioFocusCoordinator(sessionAdapter: session);
      addTearDown(coordinator.dispose);

      final fake = _FakeMkPlayer();
      var createCalls = 0;
      final player = RecordingPreviewPlayer(
        audioFocus: coordinator,
        ensureInitialized: () {},
        playerFactory: () {
          createCalls++;
          return fake;
        },
      );
      addTearDown(player.dispose);

      final captureA = Object();
      expect(await coordinator.beginCapture(captureA), isTrue);
      await player.playUrl('https://cdn.example/blocked.mp3');
      expect(createCalls, 0);
      await coordinator.endCapture(captureA);

      final entered = Completer<void>();
      final gate = Completer<void>();
      fake.openEntered = entered;
      fake.openGate = gate;

      final playFuture = player.playUrl('https://cdn.example/raced.mp3');
      await entered.future;
      expect(await coordinator.beginCapture(Object()), isTrue);
      gate.complete();
      await playFuture;

      expect(fake.openCalls, 1);
      expect(fake.playCalls, 0);
      expect(fake.stopCalls, greaterThanOrEqualTo(1));
    },
  );

  test(
    'preserves clip end boundary across interruption pause and resume',
    () async {
      final session = _FakeAudioSession();
      final coordinator = AudioFocusCoordinator(sessionAdapter: session);
      addTearDown(coordinator.dispose);

      final tmp = await Directory.systemTemp.createTemp('clip_resume_test_');
      final file = File('${tmp.path}/clip.wav')..writeAsBytesSync([1, 2, 3]);
      addTearDown(() async {
        if (await tmp.exists()) await tmp.delete(recursive: true);
      });

      final fake = _FakeMkPlayer();
      final player = RecordingPreviewPlayer(
        audioFocus: coordinator,
        ensureInitialized: () {},
        playerFactory: () => fake,
      );
      addTearDown(player.dispose);

      await player.playClip(
        file.path,
        const Duration(milliseconds: 100),
        const Duration(milliseconds: 500),
      );
      expect(fake.playCalls, 1);

      fake.positionController.add(const Duration(milliseconds: 250));
      await Future<void>.delayed(Duration.zero);
      session.interruptionsController.add(
        AudioInterruptionEvent(true, AudioInterruptionType.unknown),
      );
      await Future<void>.delayed(Duration.zero);
      expect(fake.pauseCalls, 1);

      session.interruptionsController.add(
        AudioInterruptionEvent(false, AudioInterruptionType.pause),
      );
      await Future<void>.delayed(Duration.zero);
      expect(fake.playCalls, 2);

      final stopBeforeEnd = fake.stopCalls;
      final stopped = Completer<void>();
      fake.stopCalled = stopped;
      fake.positionController.add(const Duration(milliseconds: 500));
      await stopped.future.timeout(const Duration(seconds: 2));
      expect(fake.stopCalls, stopBeforeEnd + 1);
    },
  );

  test(
    'stale delayed playUrl A does not stop or release focus for superseding playUrl B',
    () async {
      final session = _FakeAudioSession();
      final coordinator = AudioFocusCoordinator(sessionAdapter: session);
      addTearDown(coordinator.dispose);

      final fake = _FakeMkPlayer();
      final player = RecordingPreviewPlayer(
        audioFocus: coordinator,
        ensureInitialized: () {},
        playerFactory: () => fake,
      );
      addTearDown(player.dispose);

      final firstEntered = Completer<void>();
      final firstGate = Completer<void>();
      fake.openEntered = firstEntered;
      fake.openGate = firstGate;

      final playA = player.playUrl('https://cdn.example/a.mp3');
      await firstEntered.future;
      fake.openEntered = null;

      final playB = player.playUrl('https://cdn.example/b.mp3');
      await playB;
      final stopsAfterB = fake.stopCalls;
      expect(fake.playCalls, 1);

      firstGate.complete();
      await playA;

      expect(fake.stopCalls, stopsAfterB);
      expect(coordinator.isPlaybackActive(player), isTrue);
    },
  );

  test(
    'capture stays denied on retry when preview pause throws and playback continues',
    () async {
      final session = _FakeAudioSession();
      final coordinator = AudioFocusCoordinator(sessionAdapter: session);
      addTearDown(coordinator.dispose);

      final fake = _FakeMkPlayer();
      final player = RecordingPreviewPlayer(
        audioFocus: coordinator,
        ensureInitialized: () {},
        playerFactory: () => fake,
      );
      addTearDown(player.dispose);

      expect(await player.playUrl('https://cdn.example/loop.mp3'), isTrue);
      expect(coordinator.isPlaybackActive(player), isTrue);

      fake.failPauseCount = 2;
      expect(await coordinator.beginCapture(Object()), isFalse);
      expect(coordinator.isCapturing, isFalse);
      expect(fake.pauseCalls, 1);

      expect(await coordinator.beginCapture(Object()), isFalse);
      expect(coordinator.isCapturing, isFalse);
      expect(fake.pauseCalls, 2);

      expect(await coordinator.beginCapture(Object()), isTrue);
      expect(coordinator.isCapturing, isTrue);
      expect(fake.pauseCalls, 3);
    },
  );

  test(
    'failed focus pause restores clip end watcher while playback stays active',
    () async {
      final session = _FakeAudioSession();
      final coordinator = AudioFocusCoordinator(sessionAdapter: session);
      addTearDown(coordinator.dispose);

      final tmp = await Directory.systemTemp.createTemp('clip_pause_fail_');
      final file = File('${tmp.path}/clip.wav')..writeAsBytesSync([1, 2, 3]);
      addTearDown(() async {
        if (await tmp.exists()) await tmp.delete(recursive: true);
      });

      final fake = _FakeMkPlayer();
      final player = RecordingPreviewPlayer(
        audioFocus: coordinator,
        ensureInitialized: () {},
        playerFactory: () => fake,
      );
      addTearDown(player.dispose);

      await player.playClip(
        file.path,
        const Duration(milliseconds: 100),
        const Duration(milliseconds: 500),
      );

      fake.failPauseCount = 1;
      expect(await coordinator.beginCapture(Object()), isFalse);

      final stopBeforeEnd = fake.stopCalls;
      final stopped = Completer<void>();
      fake.stopCalled = stopped;
      fake.positionController.add(const Duration(milliseconds: 500));
      await stopped.future.timeout(const Duration(seconds: 2));
      expect(fake.stopCalls, stopBeforeEnd + 1);
    },
  );

  test(
    'playback handoff aborts when preview pause throws and succeeds on retry',
    () async {
      final session = _FakeAudioSession();
      final coordinator = AudioFocusCoordinator(sessionAdapter: session);
      addTearDown(coordinator.dispose);

      final fake = _FakeMkPlayer();
      final player = RecordingPreviewPlayer(
        audioFocus: coordinator,
        ensureInitialized: () {},
        playerFactory: () => fake,
      );
      addTearDown(player.dispose);

      final lesson = Object();
      expect(await player.playUrl('https://cdn.example/loop.mp3'), isTrue);
      expect(coordinator.isPlaybackActive(player), isTrue);
      session.events.clear();

      fake.failPauseCount = 1;
      expect(await coordinator.beginLesson(lesson), isFalse);
      expect(coordinator.isPlaybackActive(lesson), isFalse);
      expect(coordinator.isPlaybackActive(player), isTrue);
      expect(fake.pauseCalls, 1);
      expect(session.events, isEmpty);

      expect(await coordinator.beginLesson(lesson), isTrue);
      expect(fake.pauseCalls, 2);
      expect(coordinator.isPlaybackActive(lesson), isTrue);
      expect(coordinator.isPlaybackActive(player), isFalse);
      expect(session.events, ['setActive(true)']);
    },
  );

  test(
    'stale delayed open A throwing after open B leaves B loaded, focused, bounded, and undisposed',
    () async {
      final session = _FakeAudioSession();
      final coordinator = AudioFocusCoordinator(sessionAdapter: session);
      addTearDown(coordinator.dispose);

      final tmp = await Directory.systemTemp.createTemp('stale_open_throw_');
      final fileB = File('${tmp.path}/b.wav')..writeAsBytesSync([1, 2, 3]);
      addTearDown(() async {
        if (await tmp.exists()) await tmp.delete(recursive: true);
      });

      final fake = _FakeMkPlayer();
      final player = RecordingPreviewPlayer(
        idleTimeout: const Duration(milliseconds: 40),
        audioFocus: coordinator,
        ensureInitialized: () {},
        playerFactory: () => fake,
      );
      addTearDown(player.dispose);

      final firstEntered = Completer<void>();
      final firstGate = Completer<void>();
      fake.openEntered = firstEntered;
      fake.openGate = firstGate;

      final playA = player.playUrl('https://cdn.example/a.mp3');
      final playAError = expectLater(
        playA,
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains('open-a-failed'),
          ),
        ),
      );
      await firstEntered.future;
      fake.openEntered = null;

      await player.playClip(
        fileB.path,
        const Duration(milliseconds: 50),
        const Duration(milliseconds: 300),
      );
      final absB = fileB.absolute.path;
      expect(player.loadedPath, absB);
      expect(coordinator.isPlaybackActive(player), isTrue);

      firstGate.completeError(StateError('open-a-failed'));
      await playAError;

      expect(player.loadedPath, absB);
      expect(coordinator.isPlaybackActive(player), isTrue);

      await Future<void>.delayed(const Duration(milliseconds: 120));
      expect(player.hasNativePlayer, isTrue);
      expect(fake.disposeCalls, 0);
      expect(player.loadedPath, absB);

      final stopBeforeEnd = fake.stopCalls;
      final stopped = Completer<void>();
      fake.stopCalled = stopped;
      fake.positionController.add(const Duration(milliseconds: 300));
      await stopped.future.timeout(const Duration(seconds: 2));
      expect(fake.stopCalls, stopBeforeEnd + 1);
    },
  );

  test(
    'stale delayed resume throwing after open B leaves B loaded, focused, and undisposed',
    () async {
      final session = _FakeAudioSession();
      final coordinator = AudioFocusCoordinator(sessionAdapter: session);
      addTearDown(coordinator.dispose);

      final tmp = await Directory.systemTemp.createTemp('stale_resume_throw_');
      final fileB = File('${tmp.path}/b.wav')..writeAsBytesSync([1, 2, 3]);
      addTearDown(() async {
        if (await tmp.exists()) await tmp.delete(recursive: true);
      });

      final fake = _FakeMkPlayer();
      final player = RecordingPreviewPlayer(
        idleTimeout: const Duration(milliseconds: 40),
        audioFocus: coordinator,
        ensureInitialized: () {},
        playerFactory: () => fake,
      );
      addTearDown(player.dispose);

      expect(await player.playUrl('https://cdn.example/a.mp3'), isTrue);
      await player.pause();

      final resumeEntered = Completer<void>();
      final resumeGate = Completer<void>();
      fake.playEntered = resumeEntered;
      fake.playGate = resumeGate;

      final resumeA = player.resume();
      final resumeAError = expectLater(
        resumeA,
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains('resume-a-failed'),
          ),
        ),
      );
      await resumeEntered.future;
      fake.playEntered = null;

      expect(await player.playFile(fileB.path), isTrue);
      final absB = fileB.absolute.path;
      expect(player.loadedPath, absB);
      expect(coordinator.isPlaybackActive(player), isTrue);

      resumeGate.completeError(StateError('resume-a-failed'));
      await resumeAError;

      expect(player.loadedPath, absB);
      expect(coordinator.isPlaybackActive(player), isTrue);

      await Future<void>.delayed(const Duration(milliseconds: 120));
      expect(player.hasNativePlayer, isTrue);
      expect(fake.disposeCalls, 0);
      expect(player.loadedPath, absB);
    },
  );
}
