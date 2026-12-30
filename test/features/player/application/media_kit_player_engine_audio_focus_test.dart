import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:enjoy_player/core/audio/audio_focus_coordinator.dart';
import 'package:enjoy_player/core/media/playable_source.dart';
import 'package:enjoy_player/features/player/application/engines/media_kit/media_kit_player_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:media_kit/media_kit.dart' as mk;

final class _FakeAudioSession implements AudioSessionAdapter {
  final interruptionsController =
      StreamController<AudioInterruptionEvent>.broadcast();
  final noisyController = StreamController<void>.broadcast();
  final events = <String>[];
  bool setActiveResult = true;

  @override
  Future<void> configurePlayback() async => events.add('configurePlayback');

  @override
  Future<void> configureRecording() async => events.add('configureRecording');

  @override
  Future<bool> setActive(bool active) async {
    events.add('setActive($active)');
    return !active || setActiveResult;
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
  int openCalls = 0;
  int playCalls = 0;
  int pauseCalls = 0;
  int stopCalls = 0;
  Completer<void>? openEntered;
  Completer<void>? openGate;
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
    _playing = false;
    playingController.add(false);
  }

  @override
  Future<void> stop() async {
    stopCalls++;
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

  test(
    'open and play respect capture block, focus denial, and mid-open capture',
    () async {
      final session = _FakeAudioSession();
      final coordinator = AudioFocusCoordinator(sessionAdapter: session);
      addTearDown(() async {
        await coordinator.dispose();
        await session.close();
      });

      final fakePlayer = _FakeMkPlayer();
      final engine = MediaKitPlayerEngine(
        audioFocus: coordinator,
        ensureInitialized: () {},
        playerFactory: () => fakePlayer,
      )..noteVideoControllerAttachedForTest();
      addTearDown(engine.dispose);

      final capture = Object();
      expect(await coordinator.beginCapture(capture), isTrue);
      await engine.open(
        const RemoteUrlPlayableSource('https://cdn.example/lesson.mp3'),
      );
      await engine.play();
      expect(fakePlayer.openCalls, 0);
      expect(fakePlayer.playCalls, 0);
      await coordinator.endCapture(capture);

      session.setActiveResult = false;
      await engine.open(
        const RemoteUrlPlayableSource('https://cdn.example/lesson.mp3'),
      );
      expect(fakePlayer.openCalls, 0);
      session.setActiveResult = true;

      final entered = Completer<void>();
      final gate = Completer<void>();
      fakePlayer.openEntered = entered;
      fakePlayer.openGate = gate;

      final openFuture = engine.open(
        const RemoteUrlPlayableSource('https://cdn.example/lesson.mp3'),
      );
      await entered.future;
      expect(await coordinator.beginCapture(Object()), isTrue);
      gate.complete();
      await openFuture;

      expect(fakePlayer.openCalls, 1);
      expect(fakePlayer.playCalls, 0);
      expect(fakePlayer.stopCalls, 1);
    },
  );

  test(
    'cold-start default engine bootstraps audio focus without any preview',
    () async {
      final session = _FakeAudioSession();
      addTearDown(() async {
        await AudioFocusCoordinator.resetProcessActiveForTesting();
        await session.close();
      });
      AudioFocusCoordinator.setDefaultSessionAdapterFactoryForTesting(
        () => session,
      );
      addTearDown(
        () => AudioFocusCoordinator.setDefaultSessionAdapterFactoryForTesting(
          null,
        ),
      );

      final fakePlayer = _FakeMkPlayer();
      final engine = MediaKitPlayerEngine(
        useProcessAudioFocus: true,
        ensureInitialized: () {},
        playerFactory: () => fakePlayer,
      );
      addTearDown(engine.dispose);

      await engine.play();
      expect(session.events, ['configurePlayback', 'setActive(true)']);
      expect(fakePlayer.playCalls, 1);

      session.noisyController.add(null);
      await Future<void>.delayed(Duration.zero);
      expect(fakePlayer.pauseCalls, 1);
    },
  );

  test(
    'interruption arriving during delayed open stops playback before resume',
    () async {
      final session = _FakeAudioSession();
      final coordinator = AudioFocusCoordinator(sessionAdapter: session);
      addTearDown(() async {
        await coordinator.dispose();
        await session.close();
      });

      final fakePlayer = _FakeMkPlayer();
      final engine = MediaKitPlayerEngine(
        audioFocus: coordinator,
        ensureInitialized: () {},
        playerFactory: () => fakePlayer,
      )..noteVideoControllerAttachedForTest();
      addTearDown(engine.dispose);

      final entered = Completer<void>();
      final gate = Completer<void>();
      fakePlayer.openEntered = entered;
      fakePlayer.openGate = gate;

      final openFuture = engine.open(
        const RemoteUrlPlayableSource('https://cdn.example/interrupted.mp3'),
      );
      await entered.future;
      session.interruptionsController.add(
        AudioInterruptionEvent(true, AudioInterruptionType.unknown),
      );
      await Future<void>.delayed(Duration.zero);
      gate.complete();
      await openFuture;

      expect(fakePlayer.openCalls, 1);
      expect(fakePlayer.playCalls, 0);
      expect(fakePlayer.stopCalls, 1);
    },
  );

  test(
    'stale delayed open A does not stop or release focus for superseding open B',
    () async {
      final session = _FakeAudioSession();
      final coordinator = AudioFocusCoordinator(sessionAdapter: session);
      addTearDown(() async {
        await coordinator.dispose();
        await session.close();
      });

      final fakePlayer = _FakeMkPlayer();
      final engine = MediaKitPlayerEngine(
        audioFocus: coordinator,
        ensureInitialized: () {},
        playerFactory: () => fakePlayer,
      )..noteVideoControllerAttachedForTest();
      addTearDown(engine.dispose);

      final firstEntered = Completer<void>();
      final firstGate = Completer<void>();
      fakePlayer.openEntered = firstEntered;
      fakePlayer.openGate = firstGate;

      final openA = engine.open(
        const RemoteUrlPlayableSource('https://cdn.example/a.mp3'),
      );
      await firstEntered.future;
      fakePlayer.openEntered = null;

      final openB = engine.open(
        const RemoteUrlPlayableSource('https://cdn.example/b.mp3'),
      );
      await openB;
      expect(fakePlayer.playCalls, 1);
      expect(fakePlayer.stopCalls, 0);

      firstGate.complete();
      await openA;

      expect(fakePlayer.stopCalls, 0);
      expect(fakePlayer.playCalls, 1);
      expect(coordinator.isPlaybackActive(engine), isTrue);
    },
  );

  test(
    'current open throwing in native open or play releases focus and rethrows',
    () async {
      final session = _FakeAudioSession();
      final coordinator = AudioFocusCoordinator(sessionAdapter: session);
      addTearDown(() async {
        await coordinator.dispose();
        await session.close();
      });

      final fakePlayer = _FakeMkPlayer()..openError = StateError('open-failed');
      final engine = MediaKitPlayerEngine(
        audioFocus: coordinator,
        ensureInitialized: () {},
        playerFactory: () => fakePlayer,
      )..noteVideoControllerAttachedForTest();
      addTearDown(engine.dispose);

      await expectLater(
        engine.open(
          const RemoteUrlPlayableSource('https://cdn.example/bad-open.mp3'),
        ),
        throwsA(isA<StateError>()),
      );
      expect(coordinator.isPlaybackActive(engine), isFalse);

      fakePlayer.playError = StateError('play-failed');
      await expectLater(
        engine.open(
          const RemoteUrlPlayableSource('https://cdn.example/bad-play.mp3'),
        ),
        throwsA(isA<StateError>()),
      );
      expect(coordinator.isPlaybackActive(engine), isFalse);
    },
  );

  test(
    'stale delayed open A throwing after open B rethrows without releasing B focus',
    () async {
      final session = _FakeAudioSession();
      final coordinator = AudioFocusCoordinator(sessionAdapter: session);
      addTearDown(() async {
        await coordinator.dispose();
        await session.close();
      });

      final fakePlayer = _FakeMkPlayer();
      final engine = MediaKitPlayerEngine(
        audioFocus: coordinator,
        ensureInitialized: () {},
        playerFactory: () => fakePlayer,
      )..noteVideoControllerAttachedForTest();
      addTearDown(engine.dispose);

      final firstEntered = Completer<void>();
      final firstGate = Completer<void>();
      fakePlayer.openEntered = firstEntered;
      fakePlayer.openGate = firstGate;

      final openA = engine.open(
        const RemoteUrlPlayableSource('https://cdn.example/a-err.mp3'),
      );
      final openAError = expectLater(openA, throwsA(isA<StateError>()));
      await firstEntered.future;
      fakePlayer.openEntered = null;

      await engine.open(
        const RemoteUrlPlayableSource('https://cdn.example/b-ok.mp3'),
      );
      expect(fakePlayer.playCalls, 1);
      expect(coordinator.isPlaybackActive(engine), isTrue);

      firstGate.completeError(StateError('open-a-failed'));
      await openAError;

      expect(fakePlayer.playCalls, 1);
      expect(fakePlayer.stopCalls, 0);
      expect(coordinator.isPlaybackActive(engine), isTrue);
    },
  );

  test(
    'play and playOrPause throwing while idle release focus; play throwing while playing preserves focus',
    () async {
      final session = _FakeAudioSession();
      final coordinator = AudioFocusCoordinator(sessionAdapter: session);
      addTearDown(() async {
        await coordinator.dispose();
        await session.close();
      });

      final fakePlayer = _FakeMkPlayer()..playError = StateError('play-boom');
      final engine = MediaKitPlayerEngine(
        audioFocus: coordinator,
        ensureInitialized: () {},
        playerFactory: () => fakePlayer,
      );
      addTearDown(engine.dispose);

      await expectLater(engine.play(), throwsA(isA<StateError>()));
      expect(coordinator.isPlaybackActive(engine), isFalse);

      fakePlayer.playOrPauseError = StateError('toggle-boom');
      await expectLater(engine.playOrPause(), throwsA(isA<StateError>()));
      expect(coordinator.isPlaybackActive(engine), isFalse);

      fakePlayer
        ..playError = StateError('late-play-boom')
        ..setPlayingBeforePlayError = true;
      await expectLater(engine.play(), throwsA(isA<StateError>()));
      expect(coordinator.isPlaybackActive(engine), isTrue);
    },
  );
}
