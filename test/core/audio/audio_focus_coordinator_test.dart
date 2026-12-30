import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:enjoy_player/core/audio/audio_focus_coordinator.dart';
import 'package:enjoy_player/core/audio/media_kit_init.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

final class _FakeAudioSessionAdapter implements AudioSessionAdapter {
  final interruptionsController =
      StreamController<AudioInterruptionEvent>.broadcast();
  final noisyController = StreamController<void>.broadcast();
  final events = <String>[];
  bool setActiveResult = true;
  Completer<bool>? pendingSetActiveTrue;
  Completer<void>? setActiveTrueEntered;
  Completer<void>? pendingConfigureRecording;
  Completer<void>? configureRecordingEntered;

  @override
  Future<void> configurePlayback() async {
    events.add('configurePlayback');
  }

  @override
  Future<void> configureRecording() async {
    events.add('configureRecording');
    configureRecordingEntered?.complete();
    final pending = pendingConfigureRecording;
    if (pending != null) {
      pendingConfigureRecording = null;
      await pending.future;
    }
  }

  @override
  Future<bool> setActive(bool active) async {
    events.add('setActive($active)');
    if (active) {
      setActiveTrueEntered?.complete();
      final pending = pendingSetActiveTrue;
      if (pending != null) {
        pendingSetActiveTrue = null;
        return pending.future;
      }
      return setActiveResult;
    }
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

void main() {
  group('ensureMediaKitInitialized', () {
    tearDown(() {
      setMediaKitInitializerForTesting(null);
      resetMediaKitInitializationForTesting();
    });

    test('runs initializer once and retries after a thrown error', () {
      var calls = 0;
      resetMediaKitInitializationForTesting();
      setMediaKitInitializerForTesting(() {
        calls++;
        if (calls == 1) throw StateError('init-boom');
      });

      expect(ensureMediaKitInitialized, throwsA(isA<StateError>()));
      expect(isMediaKitInitializedForTesting, isFalse);

      ensureMediaKitInitialized();
      ensureMediaKitInitialized();
      expect(calls, 2);
      expect(isMediaKitInitializedForTesting, isTrue);
    });
  });

  group('AudioFocusCoordinator', () {
    late _FakeAudioSessionAdapter session;
    late AudioFocusCoordinator coordinator;

    setUp(() {
      session = _FakeAudioSessionAdapter();
      coordinator = AudioFocusCoordinator(sessionAdapter: session);
    });

    tearDown(() async {
      await coordinator.dispose();
      await session.close();
    });

    test('preview and lesson playback are mutually exclusive', () async {
      final lesson = Object();
      final previewA = Object();
      final previewB = Object();
      var lessonPauses = 0;
      var previewAPauses = 0;
      var previewBPauses = 0;

      coordinator.registerLesson(
        lesson,
        AudioFocusClientCallbacks(pause: () => lessonPauses++),
      );
      coordinator.registerPreview(
        previewA,
        AudioFocusClientCallbacks(pause: () => previewAPauses++),
      );
      coordinator.registerPreview(
        previewB,
        AudioFocusClientCallbacks(pause: () => previewBPauses++),
      );

      await coordinator.beginPreview(previewA);
      expect(lessonPauses, 1);
      expect(previewAPauses, 0);
      expect(previewBPauses, 1);
      expect(session.events, ['configurePlayback', 'setActive(true)']);

      await coordinator.beginLesson(lesson);
      expect(lessonPauses, 1);
      expect(previewAPauses, 1);
      expect(previewBPauses, 2);
    });

    test(
      'capture pauses playback and restores playback session on end',
      () async {
        final lesson = Object();
        final preview = Object();
        final captureA = Object();
        final captureB = Object();
        var lessonPauses = 0;
        var previewPauses = 0;

        coordinator.registerLesson(
          lesson,
          AudioFocusClientCallbacks(pause: () => lessonPauses++),
        );
        coordinator.registerPreview(
          preview,
          AudioFocusClientCallbacks(pause: () => previewPauses++),
        );

        await coordinator.beginCapture(captureA);
        await coordinator.beginCapture(captureB);
        expect(coordinator.isCapturing, isTrue);
        expect(lessonPauses, 2);
        expect(previewPauses, 2);
        expect(session.events, ['configureRecording', 'setActive(true)']);

        await coordinator.endCapture(captureA);
        expect(coordinator.isCapturing, isTrue);
        expect(session.events, ['configureRecording', 'setActive(true)']);

        await coordinator.endCapture(captureB);
        expect(coordinator.isCapturing, isFalse);
        expect(session.events, [
          'configureRecording',
          'setActive(true)',
          'setActive(false)',
          'configurePlayback',
        ]);
      },
    );

    test(
      'interruptions pause on begin and respect resume hint only when idle',
      () async {
        final lesson = Object();
        var playing = true;
        var pauses = 0;
        var resumes = 0;

        coordinator.registerLesson(
          lesson,
          AudioFocusClientCallbacks(
            pause: () {
              pauses++;
              playing = false;
            },
            resume: () {
              resumes++;
              playing = true;
            },
            isPlaying: () => playing,
          ),
        );

        await coordinator.beginLesson(lesson);
        session.interruptionsController.add(
          AudioInterruptionEvent(true, AudioInterruptionType.unknown),
        );
        await Future<void>.delayed(Duration.zero);
        expect(pauses, 1);
        expect(resumes, 0);

        session.interruptionsController.add(
          AudioInterruptionEvent(false, AudioInterruptionType.pause),
        );
        await Future<void>.delayed(Duration.zero);
        expect(resumes, 1);

        session.interruptionsController.add(
          AudioInterruptionEvent(true, AudioInterruptionType.unknown),
        );
        await Future<void>.delayed(Duration.zero);
        session.interruptionsController.add(
          AudioInterruptionEvent(false, AudioInterruptionType.unknown),
        );
        await Future<void>.delayed(Duration.zero);
        expect(pauses, 2);
        expect(resumes, 1);

        session.interruptionsController.add(
          AudioInterruptionEvent(true, AudioInterruptionType.pause),
        );
        await Future<void>.delayed(Duration.zero);
        await coordinator.beginCapture(Object());
        session.interruptionsController.add(
          AudioInterruptionEvent(false, AudioInterruptionType.pause),
        );
        await Future<void>.delayed(Duration.zero);
        expect(resumes, 1);
      },
    );

    test('becomingNoisy pauses playback and clears pending resume', () async {
      final lesson = Object();
      var playing = true;
      var pauses = 0;
      var resumes = 0;

      coordinator.registerLesson(
        lesson,
        AudioFocusClientCallbacks(
          pause: () {
            pauses++;
            playing = false;
          },
          resume: () {
            resumes++;
            playing = true;
          },
          isPlaying: () => playing,
        ),
      );

      await coordinator.beginLesson(lesson);
      session.interruptionsController.add(
        AudioInterruptionEvent(true, AudioInterruptionType.unknown),
      );
      await Future<void>.delayed(Duration.zero);
      session.noisyController.add(null);
      await Future<void>.delayed(Duration.zero);
      session.interruptionsController.add(
        AudioInterruptionEvent(false, AudioInterruptionType.pause),
      );
      await Future<void>.delayed(Duration.zero);

      expect(pauses, 2);
      expect(resumes, 0);
    });

    test(
      'rejects lesson and preview playback while capture is active',
      () async {
        final capture = Object();
        final lesson = Object();
        final preview = Object();

        expect(await coordinator.beginCapture(capture), isTrue);
        session.events.clear();

        expect(await coordinator.beginLesson(lesson), isFalse);
        expect(await coordinator.beginPreview(preview), isFalse);
        expect(coordinator.isPlaybackActive(lesson), isFalse);
        expect(coordinator.isPlaybackActive(preview), isFalse);
        expect(session.events, isEmpty);
      },
    );

    test(
      'capture starting during pending playback activation invalidates grant',
      () async {
        final preview = Object();
        final capture = Object();
        final entered = Completer<void>();
        final gate = Completer<bool>();
        session.setActiveTrueEntered = entered;
        session.pendingSetActiveTrue = gate;

        final previewFuture = coordinator.beginPreview(preview);
        await entered.future;
        session.setActiveTrueEntered = null;

        final captureFuture = coordinator.beginCapture(capture);
        gate.complete(true);

        expect(await previewFuture, isFalse);
        expect(await captureFuture, isTrue);
        expect(coordinator.isCapturing, isTrue);
        expect(coordinator.isPlaybackActive(preview), isFalse);
      },
    );

    test(
      'propagates OS setActive(true) denial and rolls back ownership',
      () async {
        session.setActiveResult = false;
        final lesson = Object();
        final preview = Object();
        final capture = Object();

        expect(await coordinator.beginLesson(lesson), isFalse);
        expect(coordinator.isPlaybackActive(lesson), isFalse);

        expect(await coordinator.beginPreview(preview), isFalse);
        expect(coordinator.isPlaybackActive(preview), isFalse);

        expect(await coordinator.beginCapture(capture), isFalse);
        expect(coordinator.isCapturing, isFalse);
      },
    );

    test(
      'deactivates session when last owner releases, not across handoff',
      () async {
        final preview = Object();
        final lesson = Object();

        expect(await coordinator.beginPreview(preview), isTrue);
        coordinator.releasePreview(preview);
        await Future<void>.delayed(Duration.zero);
        expect(session.events, [
          'configurePlayback',
          'setActive(true)',
          'setActive(false)',
        ]);

        session.events.clear();
        expect(await coordinator.beginPreview(preview), isTrue);
        coordinator.releasePreview(preview);
        expect(await coordinator.beginLesson(lesson), isTrue);
        await Future<void>.delayed(Duration.zero);
        expect(session.events, ['setActive(true)', 'setActive(true)']);
      },
    );

    test('provider claims lazily bootstrapped process coordinator', () async {
      final bootstrapSession = _FakeAudioSessionAdapter();
      addTearDown(() async {
        await AudioFocusCoordinator.resetProcessActiveForTesting();
        await bootstrapSession.close();
      });
      AudioFocusCoordinator.setDefaultSessionAdapterFactoryForTesting(
        () => bootstrapSession,
      );
      addTearDown(
        () => AudioFocusCoordinator.setDefaultSessionAdapterFactoryForTesting(
          null,
        ),
      );

      final bootstrapped = AudioFocusCoordinator.ensureProcessActive();
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final fromProvider = container.read(audioFocusCoordinatorProvider);
      expect(identical(bootstrapped, fromProvider), isTrue);
    });

    test(
      'overlapping beginLesson calls for same token do not clear newer owner',
      () async {
        final lesson = Object();
        final enteredFirst = Completer<void>();
        final gateFirst = Completer<bool>();
        session.setActiveTrueEntered = enteredFirst;
        session.pendingSetActiveTrue = gateFirst;

        final first = coordinator.beginLesson(lesson);
        await enteredFirst.future;
        session.setActiveTrueEntered = null;

        final second = coordinator.beginLesson(lesson);
        gateFirst.complete(true);

        expect(await first, isFalse);
        expect(await second, isTrue);
        expect(coordinator.isPlaybackActive(lesson), isTrue);
      },
    );

    test(
      'interruption begin during pending activation invalidates grant',
      () async {
        final lesson = Object();
        final entered = Completer<void>();
        final gate = Completer<bool>();
        session.setActiveTrueEntered = entered;
        session.pendingSetActiveTrue = gate;

        final pending = coordinator.beginLesson(lesson);
        await entered.future;
        session.setActiveTrueEntered = null;

        session.interruptionsController.add(
          AudioInterruptionEvent(true, AudioInterruptionType.unknown),
        );
        await Future<void>.delayed(Duration.zero);
        gate.complete(true);

        expect(await pending, isFalse);
        expect(coordinator.isPlaybackActive(lesson), isFalse);
      },
    );

    test(
      'rejects preview request during active interruption until OS sends end',
      () async {
        final lesson = Object();
        final preview = Object();
        expect(await coordinator.beginLesson(lesson), isTrue);

        session.interruptionsController.add(
          AudioInterruptionEvent(true, AudioInterruptionType.unknown),
        );
        await Future<void>.delayed(Duration.zero);

        expect(await coordinator.beginPreview(preview), isFalse);
        expect(coordinator.isPlaybackActive(preview), isFalse);

        session.interruptionsController.add(
          AudioInterruptionEvent(false, AudioInterruptionType.unknown),
        );
        await Future<void>.delayed(Duration.zero);

        expect(await coordinator.beginPreview(preview), isTrue);
        expect(coordinator.isPlaybackActive(preview), isTrue);
      },
    );

    test(
      'denied capture during interruption keeps latch until OS sends end',
      () async {
        final capture = Object();
        final preview = Object();

        await coordinator.beginPreview(Object());
        session.interruptionsController.add(
          AudioInterruptionEvent(true, AudioInterruptionType.unknown),
        );
        await Future<void>.delayed(Duration.zero);

        expect(await coordinator.beginCapture(capture), isFalse);
        expect(coordinator.isCapturing, isFalse);
        expect(await coordinator.beginPreview(preview), isFalse);

        session.interruptionsController.add(
          AudioInterruptionEvent(false, AudioInterruptionType.unknown),
        );
        await Future<void>.delayed(Duration.zero);

        expect(await coordinator.beginPreview(preview), isTrue);
        expect(coordinator.isPlaybackActive(preview), isTrue);
      },
    );

    test(
      'interruption begin during pending capture setActive invalidates grant and unwinds session',
      () async {
        final capture = Object();
        final entered = Completer<void>();
        final gate = Completer<bool>();
        session.setActiveTrueEntered = entered;
        session.pendingSetActiveTrue = gate;

        final pending = coordinator.beginCapture(capture);
        await entered.future;
        session.setActiveTrueEntered = null;

        session.interruptionsController.add(
          AudioInterruptionEvent(true, AudioInterruptionType.unknown),
        );
        await Future<void>.delayed(Duration.zero);
        gate.complete(true);

        expect(await pending, isFalse);
        expect(coordinator.isCapturing, isFalse);
        expect(session.events, [
          'configureRecording',
          'setActive(true)',
          'setActive(false)',
          'configurePlayback',
        ]);
      },
    );

    test(
      'interruption begin during pending configureRecording invalidates capture without activating',
      () async {
        final capture = Object();
        final entered = Completer<void>();
        final gate = Completer<void>();
        session.configureRecordingEntered = entered;
        session.pendingConfigureRecording = gate;

        final pending = coordinator.beginCapture(capture);
        await entered.future;
        session.configureRecordingEntered = null;

        session.interruptionsController.add(
          AudioInterruptionEvent(true, AudioInterruptionType.unknown),
        );
        await Future<void>.delayed(Duration.zero);
        gate.complete();

        expect(await pending, isFalse);
        expect(coordinator.isCapturing, isFalse);
        expect(session.events, ['configureRecording', 'configurePlayback']);
      },
    );

    test(
      'interruption begin and end during pending capture setActive still invalidates attempt',
      () async {
        final capture = Object();
        final entered = Completer<void>();
        final gate = Completer<bool>();
        session.setActiveTrueEntered = entered;
        session.pendingSetActiveTrue = gate;

        final pending = coordinator.beginCapture(capture);
        await entered.future;
        session.setActiveTrueEntered = null;

        session.interruptionsController.add(
          AudioInterruptionEvent(true, AudioInterruptionType.unknown),
        );
        await Future<void>.delayed(Duration.zero);
        session.interruptionsController.add(
          AudioInterruptionEvent(false, AudioInterruptionType.pause),
        );
        await Future<void>.delayed(Duration.zero);
        gate.complete(true);

        expect(await pending, isFalse);
        expect(coordinator.isCapturing, isFalse);
        expect(session.events, [
          'configureRecording',
          'setActive(true)',
          'setActive(false)',
          'configurePlayback',
        ]);
      },
    );

    test(
      'overlapping captures interrupted during first activation unwind session when both drain',
      () async {
        final captureA = Object();
        final captureB = Object();
        final entered = Completer<void>();
        final gate = Completer<bool>();
        session.setActiveTrueEntered = entered;
        session.pendingSetActiveTrue = gate;

        final pendingA = coordinator.beginCapture(captureA);
        await entered.future;
        session.setActiveTrueEntered = null;

        final pendingB = coordinator.beginCapture(captureB);
        await Future<void>.delayed(Duration.zero);

        session.interruptionsController.add(
          AudioInterruptionEvent(true, AudioInterruptionType.unknown),
        );
        await Future<void>.delayed(Duration.zero);
        gate.complete(true);

        expect(await pendingA, isFalse);
        expect(await pendingB, isFalse);
        expect(coordinator.isCapturing, isFalse);
        expect(session.events, [
          'configureRecording',
          'setActive(true)',
          'setActive(false)',
          'configurePlayback',
        ]);
      },
    );

    test(
      'capture rolls back token when any active client pause callback throws',
      () async {
        final lesson = Object();
        final capture = Object();
        coordinator.registerLesson(
          lesson,
          AudioFocusClientCallbacks(
            pause: () => throw StateError('pause-boom'),
          ),
        );
        session.events.clear();

        expect(await coordinator.beginCapture(capture), isFalse);
        expect(coordinator.isCapturing, isFalse);
        expect(session.events, isEmpty);
      },
    );

    test(
      'release during pending activation invalidates grant and only deactivates when ownerless',
      () async {
        final first = Object();
        final enteredFirst = Completer<void>();
        final gateFirst = Completer<bool>();
        session.setActiveTrueEntered = enteredFirst;
        session.pendingSetActiveTrue = gateFirst;

        final pendingFirst = coordinator.beginPreview(first);
        await enteredFirst.future;
        session.setActiveTrueEntered = null;

        coordinator.releasePreview(first);
        gateFirst.complete(true);

        expect(await pendingFirst, isFalse);
        expect(coordinator.isPlaybackActive(first), isFalse);
        expect(session.events, [
          'configurePlayback',
          'setActive(true)',
          'setActive(false)',
        ]);

        session.events.clear();
        final secondEntered = Completer<void>();
        final secondGate = Completer<bool>();
        final oldPreview = Object();
        final successor = Object();
        session.setActiveTrueEntered = secondEntered;
        session.pendingSetActiveTrue = secondGate;

        final pendingOld = coordinator.beginPreview(oldPreview);
        await secondEntered.future;
        session.setActiveTrueEntered = null;

        coordinator.releasePreview(oldPreview);
        final pendingSuccessor = coordinator.beginPreview(successor);
        secondGate.complete(true);

        expect(await pendingOld, isFalse);
        expect(await pendingSuccessor, isTrue);
        expect(coordinator.isPlaybackActive(oldPreview), isFalse);
        expect(coordinator.isPlaybackActive(successor), isTrue);
        expect(session.events, ['setActive(true)', 'setActive(true)']);
      },
    );

    test(
      'beginPreview aborts and preserves lesson ownership when lesson pause throws',
      () async {
        final lesson = Object();
        final preview = Object();
        var failPause = false;
        coordinator.registerLesson(
          lesson,
          AudioFocusClientCallbacks(
            pause: () {
              if (failPause) throw StateError('lesson-pause-boom');
            },
          ),
        );
        expect(await coordinator.beginLesson(lesson), isTrue);
        session.events.clear();

        failPause = true;
        expect(await coordinator.beginPreview(preview), isFalse);
        expect(coordinator.isPlaybackActive(preview), isFalse);
        expect(coordinator.isPlaybackActive(lesson), isTrue);
        expect(session.events, isEmpty);

        failPause = false;
        expect(await coordinator.beginPreview(preview), isTrue);
        expect(coordinator.isPlaybackActive(preview), isTrue);
        expect(coordinator.isPlaybackActive(lesson), isFalse);
        expect(session.events, ['setActive(true)']);
      },
    );

    test(
      'failed handoff does not resurrect prior owner released or unregistered mid-pause',
      () async {
        final prior = Object();
        final next = Object();
        final pauseEntered = Completer<void>();
        final pauseGate = Completer<void>();
        late void Function() unregisterPrior;
        unregisterPrior = coordinator.registerPreview(
          prior,
          AudioFocusClientCallbacks(
            pause: () async {
              if (!pauseEntered.isCompleted) pauseEntered.complete();
              await pauseGate.future;
              throw StateError('pause-failed-after-release');
            },
          ),
        );
        expect(await coordinator.beginPreview(prior), isTrue);
        session.events.clear();

        final pendingNext = coordinator.beginLesson(next);
        await pauseEntered.future;
        unregisterPrior();
        pauseGate.complete();

        expect(await pendingNext, isFalse);
        expect(coordinator.isPlaybackActive(prior), isFalse);
        expect(coordinator.isPlaybackActive(next), isFalse);
        await Future<void>.delayed(Duration.zero);
        expect(session.events, ['setActive(false)']);

        session.events.clear();
        final capturePrior = Object();
        final captureEntered = Completer<void>();
        final captureGate = Completer<void>();
        coordinator.registerPreview(
          capturePrior,
          AudioFocusClientCallbacks(
            pause: () async {
              if (!captureEntered.isCompleted) captureEntered.complete();
              await captureGate.future;
              throw StateError('capture-pause-failed-after-release');
            },
          ),
        );
        expect(await coordinator.beginPreview(capturePrior), isTrue);
        session.events.clear();

        final pendingCapture = coordinator.beginCapture(Object());
        await captureEntered.future;
        coordinator.releasePreview(capturePrior);
        captureGate.complete();

        expect(await pendingCapture, isFalse);
        expect(coordinator.isCapturing, isFalse);
        expect(coordinator.isPlaybackActive(capturePrior), isFalse);
        await Future<void>.delayed(Duration.zero);
        expect(session.events, ['setActive(false)']);
      },
    );
  });
}
