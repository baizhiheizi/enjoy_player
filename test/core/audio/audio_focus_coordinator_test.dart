import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:enjoy_player/core/audio/audio_focus_coordinator.dart';
import 'package:enjoy_player/core/audio/media_kit_init.dart';
import 'package:flutter_test/flutter_test.dart';

final class _FakeAudioSessionAdapter implements AudioSessionAdapter {
  final interruptionsController =
      StreamController<AudioInterruptionEvent>.broadcast();
  final noisyController = StreamController<void>.broadcast();
  final events = <String>[];

  @override
  Future<void> configurePlayback() async {
    events.add('configurePlayback');
  }

  @override
  Future<void> configureRecording() async {
    events.add('configureRecording');
  }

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
  });
}
