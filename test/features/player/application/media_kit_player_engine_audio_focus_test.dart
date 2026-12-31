import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:enjoy_player/core/audio/audio_focus_coordinator.dart';
import 'package:enjoy_player/core/media/playable_source.dart';
import 'package:enjoy_player/features/player/application/engines/media_kit/media_kit_player_engine.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../fakes/fakes.dart';

void main() {
  test('calls ensureInitialized lazily before creating player and coordinates audio focus', () async {
    final session = FakeAudioSessionAdapter();
    final coordinator = AudioFocusCoordinator(sessionAdapter: session);
    addTearDown(() async {
      await coordinator.dispose();
      await session.close();
    });

    final events = <String>[];
    final fakePlayer = FakeMkPlayer();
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
  });

  test(
    'open and play respect capture block, focus denial, and mid-open capture',
    () async {
      final session = FakeAudioSessionAdapter();
      final coordinator = AudioFocusCoordinator(sessionAdapter: session);
      addTearDown(() async {
        await coordinator.dispose();
        await session.close();
      });

      final fakePlayer = FakeMkPlayer();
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
      final session = FakeAudioSessionAdapter();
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

      final fakePlayer = FakeMkPlayer();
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
      final session = FakeAudioSessionAdapter();
      final coordinator = AudioFocusCoordinator(sessionAdapter: session);
      addTearDown(() async {
        await coordinator.dispose();
        await session.close();
      });

      final fakePlayer = FakeMkPlayer();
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

  test('stale delayed open A does not stop or release focus for superseding open B', () async {
    final session = FakeAudioSessionAdapter();
    final coordinator = AudioFocusCoordinator(sessionAdapter: session);
    addTearDown(() async {
      await coordinator.dispose();
      await session.close();
    });

    final fakePlayer = FakeMkPlayer();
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
  });

  test(
    'current open throwing in native open or play releases focus and rethrows',
    () async {
      final session = FakeAudioSessionAdapter();
      final coordinator = AudioFocusCoordinator(sessionAdapter: session);
      addTearDown(() async {
        await coordinator.dispose();
        await session.close();
      });

      final fakePlayer = FakeMkPlayer()..openError = StateError('open-failed');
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

  test('stale delayed open A throwing after open B rethrows without releasing B focus', () async {
    final session = FakeAudioSessionAdapter();
    final coordinator = AudioFocusCoordinator(sessionAdapter: session);
    addTearDown(() async {
      await coordinator.dispose();
      await session.close();
    });

    final fakePlayer = FakeMkPlayer();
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
  });

  test('play and playOrPause throwing while idle release focus; play throwing while playing preserves focus', () async {
    final session = FakeAudioSessionAdapter();
    final coordinator = AudioFocusCoordinator(sessionAdapter: session);
    addTearDown(() async {
      await coordinator.dispose();
      await session.close();
    });

    final fakePlayer = FakeMkPlayer()..playError = StateError('play-boom');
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
  });
}
