import 'dart:async';
import 'dart:io';

import 'package:audio_session/audio_session.dart';
import 'package:enjoy_player/core/audio/audio_focus_coordinator.dart';
import 'package:enjoy_player/core/audio/recording_preview_player.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fakes/fakes.dart';

void main() {
  test('allocates lazily after init and releases after idle timeout on stop/complete', () async {
    final events = <String>[];
    final created = <FakeMkPlayer>[];
    final player = RecordingPreviewPlayer(
      idleTimeout: const Duration(milliseconds: 80),
      ensureInitialized: () => events.add('init'),
      playerFactory: () {
        events.add('create');
        final fake = FakeMkPlayer();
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
  });

  test('missing file fails before allocating native player', () async {
    var createCalls = 0;
    final player = RecordingPreviewPlayer(
      idleTimeout: const Duration(milliseconds: 80),
      ensureInitialized: () {},
      playerFactory: () {
        createCalls++;
        return FakeMkPlayer();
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
    final created = <FakeMkPlayer>[];
    final player = RecordingPreviewPlayer(
      idleTimeout: const Duration(milliseconds: 120),
      ensureInitialized: () {},
      playerFactory: () {
        createCalls++;
        final fake = FakeMkPlayer();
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
      final session = FakeAudioSessionAdapter(closeOnDispose: true);
      final coordinator = AudioFocusCoordinator(sessionAdapter: session);
      addTearDown(coordinator.dispose);

      final fake = FakeMkPlayer();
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
      final session = FakeAudioSessionAdapter(closeOnDispose: true);
      final coordinator = AudioFocusCoordinator(sessionAdapter: session);
      addTearDown(coordinator.dispose);

      final tmp = await Directory.systemTemp.createTemp('clip_resume_test_');
      final file = File('${tmp.path}/clip.wav')..writeAsBytesSync([1, 2, 3]);
      addTearDown(() async {
        if (await tmp.exists()) await tmp.delete(recursive: true);
      });

      final fake = FakeMkPlayer();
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

  test('stale delayed playUrl A does not stop or release focus for superseding playUrl B', () async {
    final session = FakeAudioSessionAdapter(closeOnDispose: true);
    final coordinator = AudioFocusCoordinator(sessionAdapter: session);
    addTearDown(coordinator.dispose);

    final fake = FakeMkPlayer();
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
  });

  test('capture stays denied on retry when preview pause throws and playback continues', () async {
    final session = FakeAudioSessionAdapter(closeOnDispose: true);
    final coordinator = AudioFocusCoordinator(sessionAdapter: session);
    addTearDown(coordinator.dispose);

    final fake = FakeMkPlayer();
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
  });

  test(
    'failed focus pause restores clip end watcher while playback stays active',
    () async {
      final session = FakeAudioSessionAdapter(closeOnDispose: true);
      final coordinator = AudioFocusCoordinator(sessionAdapter: session);
      addTearDown(coordinator.dispose);

      final tmp = await Directory.systemTemp.createTemp('clip_pause_fail_');
      final file = File('${tmp.path}/clip.wav')..writeAsBytesSync([1, 2, 3]);
      addTearDown(() async {
        if (await tmp.exists()) await tmp.delete(recursive: true);
      });

      final fake = FakeMkPlayer();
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
      final session = FakeAudioSessionAdapter(closeOnDispose: true);
      final coordinator = AudioFocusCoordinator(sessionAdapter: session);
      addTearDown(coordinator.dispose);

      final fake = FakeMkPlayer();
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

  test('stale delayed open A throwing after open B leaves B loaded, focused, bounded, and undisposed', () async {
    final session = FakeAudioSessionAdapter(closeOnDispose: true);
    final coordinator = AudioFocusCoordinator(sessionAdapter: session);
    addTearDown(coordinator.dispose);

    final tmp = await Directory.systemTemp.createTemp('stale_open_throw_');
    final fileB = File('${tmp.path}/b.wav')..writeAsBytesSync([1, 2, 3]);
    addTearDown(() async {
      if (await tmp.exists()) await tmp.delete(recursive: true);
    });

    final fake = FakeMkPlayer();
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
  });

  test('stale delayed resume throwing after open B leaves B loaded, focused, and undisposed', () async {
    final session = FakeAudioSessionAdapter(closeOnDispose: true);
    final coordinator = AudioFocusCoordinator(sessionAdapter: session);
    addTearDown(coordinator.dispose);

    final tmp = await Directory.systemTemp.createTemp('stale_resume_throw_');
    final fileB = File('${tmp.path}/b.wav')..writeAsBytesSync([1, 2, 3]);
    addTearDown(() async {
      if (await tmp.exists()) await tmp.delete(recursive: true);
    });

    final fake = FakeMkPlayer();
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
  });
}
