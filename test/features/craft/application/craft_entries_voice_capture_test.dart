import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:enjoy_player/core/audio/mic_capture_session.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_controller.dart';
import 'package:enjoy_player/features/craft/domain/craft_failure.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:record/record.dart';

import '../../../helpers/fake_mic_recorder.dart';
import '../../../helpers/temp_dir_cleanup.dart';
import '../../../support/test_path_provider.dart';
import '_craft_entries_test_harness.dart';

void main() {
  test(
    'denied mic permission fails capture with the ASR failure and releases the global capture flag',
    () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final root = await Directory.systemTemp.createTemp(
        'craft_capture_perm_test_',
      );
      addTearDown(() => deleteTempDir(root));
      final originalPathProvider = PathProviderPlatform.instance;
      PathProviderPlatform.instance = TestPathProvider(root.path);
      addTearDown(() => PathProviderPlatform.instance = originalPathProvider);

      final container = craftTestContainer(
        db,
        cacheDir: root,
        micFactory: () => MicCaptureSession(
          recorderFactory: () => FakeMicRecorder()..permissionGranted = false,
        ),
      );
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      final ctrl = container.read(craftEntriesControllerProvider.notifier);
      await ctrl.startVoiceCapture();

      final state = container.read(craftEntriesControllerProvider);
      expect(state.isCapturing, isFalse);
      expect(state.failure, isA<CraftAsrFailure>());
      expect(craftCaptureActive.value, isFalse);
    },
  );

  group('Craft voice capture lifecycle and limits', () {
    test(
      'voice capture records WAV and release or cancel mid-startup discards late recorder',
      () async {
        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        final root = await Directory.systemTemp.createTemp(
          'craft_voice_pending_test_',
        );
        addTearDown(() => deleteTempDir(root));
        final originalPathProvider = PathProviderPlatform.instance;
        PathProviderPlatform.instance = TestPathProvider(root.path);
        addTearDown(() => PathProviderPlatform.instance = originalPathProvider);

        final gated1 = GatedFakeMicRecorder();
        final gated2 = GatedFakeMicRecorder();
        final ready = FakeMicRecorder();
        var micIndex = 0;
        final sessionRecorders = [gated1, gated2, ready];

        final container = craftTestContainer(
          db,
          cacheDir: root,
          micFactory: () {
            final assigned = micIndex < sessionRecorders.length
                ? sessionRecorders[micIndex++]
                : FakeMicRecorder();
            var used = false;
            return MicCaptureSession(
              recorderFactory: () {
                if (!used) {
                  used = true;
                  return assigned;
                }
                return FakeMicRecorder();
              },
            );
          },
        );
        addTearDown(container.dispose);

        await container.read(authCtrlProvider.future);
        final ctrl = container.read(craftEntriesControllerProvider.notifier);

        final releaseStartFuture = ctrl.startVoiceCapture();
        while (gated1.startedPaths.isEmpty) {
          await pumpEventQueue();
        }
        var state = container.read(craftEntriesControllerProvider);
        expect(state.isStartingCapture, isTrue);
        expect(state.isCapturing, isFalse);
        expect(craftCaptureActive.value, isTrue);
        expect(gated1.lastConfig?.encoder, AudioEncoder.wav);
        expect(gated1.startedPaths.single, endsWith('.wav'));

        await ctrl.stopAndSubmitVoice();
        state = container.read(craftEntriesControllerProvider);
        expect(state.isStartingCapture, isFalse);
        expect(state.isCapturing, isFalse);
        expect(craftCaptureActive.value, isFalse);

        gated1.startGate.complete();
        await releaseStartFuture;
        expect(gated1.stopCalls, greaterThanOrEqualTo(1));
        expect(
          container.read(craftEntriesControllerProvider).isCapturing,
          isFalse,
        );

        final cancelStartFuture = ctrl.startVoiceCapture();
        while (gated2.startedPaths.isEmpty) {
          await pumpEventQueue();
        }
        expect(
          container.read(craftEntriesControllerProvider).isStartingCapture,
          isTrue,
        );

        await ctrl.cancelCapture();
        expect(
          container.read(craftEntriesControllerProvider).isStartingCapture,
          isFalse,
        );

        gated2.startGate.complete();
        await cancelStartFuture;
        expect(gated2.stopCalls, greaterThanOrEqualTo(1));
        expect(
          container.read(craftEntriesControllerProvider).isCapturing,
          isFalse,
        );

        await ctrl.startVoiceCapture();
        expect(
          container.read(craftEntriesControllerProvider).isCapturing,
          isTrue,
        );
        expect(ready.startedPaths.single, endsWith('.wav'));
      },
    );

    test(
      'voice capture stops at 180s limit without auto-uploading and honors explicit submit or cancel',
      () async {
        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        final root = await Directory.systemTemp.createTemp(
          'craft_voice_cap_test_',
        );
        addTearDown(() => deleteTempDir(root));
        final originalPathProvider = PathProviderPlatform.instance;
        PathProviderPlatform.instance = TestPathProvider(root.path);
        addTearDown(() => PathProviderPlatform.instance = originalPathProvider);

        final voiceFile = File(p.join(root.path, 'long_voice.wav'))
          ..writeAsBytesSync(List<int>.filled(512, 7));
        final recorder = FakeMicRecorder()..stopResult = () => voiceFile.path;
        final timers = <FakeTimer>[];
        final fakeApi = VoiceRecordingCraftAiApi();

        final container = craftTestContainer(
          db,
          cacheDir: root,
          craftAiApi: fakeApi,
          micFactory: () => MicCaptureSession(recorderFactory: () => recorder),
        );
        addTearDown(container.dispose);

        await container.read(authCtrlProvider.future);
        final ctrl = container.read(craftEntriesControllerProvider.notifier);
        ctrl.voiceCaptureLimitTimerFactory = (duration, callback) {
          final timer = FakeTimer(duration, callback);
          timers.add(timer);
          return timer;
        };

        await ctrl.startVoiceCapture();
        expect(timers.single.duration, kCraftMaxVoiceDuration);
        expect(
          container.read(craftEntriesControllerProvider).isCapturing,
          isTrue,
        );

        timers.single.fire();
        await pumpEventQueue();
        await pumpEventQueue();

        final cappedState = container.read(craftEntriesControllerProvider);
        expect(recorder.stopCalls, 1);
        expect(fakeApi.prepareCalls, 0);
        expect(fakeApi.voiceCalls, 0);
        expect(cappedState.isCapturing, isTrue);
        expect(cappedState.isVoiceLimitReached, isTrue);
        expect(await voiceFile.exists(), isTrue);

        await ctrl.stopAndSubmitVoice();

        final doneState = container.read(craftEntriesControllerProvider);
        expect(recorder.stopCalls, 1);
        expect(fakeApi.prepareCalls, 1);
        expect(fakeApi.voiceCalls, 0);
        expect(doneState.draftReview, isNotNull);
        expect(doneState.isCapturing, isFalse);
        expect(doneState.isVoiceLimitReached, isFalse);
        expect(await voiceFile.exists(), isFalse);
      },
    );

    test(
      'cancelling after 180s limit discards the recorded clip without uploading',
      () async {
        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        final root = await Directory.systemTemp.createTemp(
          'craft_voice_cap_cancel_',
        );
        addTearDown(() => deleteTempDir(root));
        final originalPathProvider = PathProviderPlatform.instance;
        PathProviderPlatform.instance = TestPathProvider(root.path);
        addTearDown(() => PathProviderPlatform.instance = originalPathProvider);

        final voiceFile = File(p.join(root.path, 'capped_cancel.wav'))
          ..writeAsBytesSync(List<int>.filled(512, 7));
        final recorder = FakeMicRecorder()..stopResult = () => voiceFile.path;
        final timers = <FakeTimer>[];
        final fakeApi = VoiceRecordingCraftAiApi();

        final container = craftTestContainer(
          db,
          cacheDir: root,
          craftAiApi: fakeApi,
          micFactory: () => MicCaptureSession(recorderFactory: () => recorder),
        );
        addTearDown(container.dispose);

        await container.read(authCtrlProvider.future);
        final ctrl = container.read(craftEntriesControllerProvider.notifier);
        ctrl.voiceCaptureLimitTimerFactory = (duration, callback) {
          final timer = FakeTimer(duration, callback);
          timers.add(timer);
          return timer;
        };

        await ctrl.startVoiceCapture();
        timers.single.fire();
        await pumpEventQueue();
        await pumpEventQueue();

        expect(
          container.read(craftEntriesControllerProvider).isVoiceLimitReached,
          isTrue,
        );
        expect(fakeApi.voiceCalls, 0);

        await ctrl.cancelCapture();

        final state = container.read(craftEntriesControllerProvider);
        expect(state.isCapturing, isFalse);
        expect(state.isVoiceLimitReached, isFalse);
        expect(fakeApi.voiceCalls, 0);
        expect(await voiceFile.exists(), isFalse);
      },
    );

    test(
      'account switch while stopAndSubmitVoice awaits stop discards WAV without uploading',
      () async {
        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        final root = await Directory.systemTemp.createTemp(
          'craft_voice_stop_switch_',
        );
        addTearDown(() => deleteTempDir(root));
        final originalPathProvider = PathProviderPlatform.instance;
        PathProviderPlatform.instance = TestPathProvider(root.path);
        addTearDown(() => PathProviderPlatform.instance = originalPathProvider);

        final voiceFile = File(p.join(root.path, 'u1_voice.wav'))
          ..writeAsBytesSync(List<int>.filled(512, 9));
        final stopGate = Completer<void>();
        final recorder = GatedStopFakeMicRecorder(stopGate)
          ..stopResult = () => voiceFile.path;
        final auth = newMutableCraftAuth();
        final fakeApi = VoiceRecordingCraftAiApi();

        final container = craftTestContainer(
          db,
          cacheDir: root,
          craftAiApi: fakeApi,
          micFactory: () => MicCaptureSession(recorderFactory: () => recorder),
          auth: auth,
        );
        addTearDown(container.dispose);

        await container.read(authCtrlProvider.future);
        final ctrl = container.read(craftEntriesControllerProvider.notifier);

        await ctrl.startVoiceCapture();
        final submitFuture = ctrl.stopAndSubmitVoice();
        await pumpEventQueue();

        auth.switchTo('u2');
        await pumpEventQueue();
        stopGate.complete();
        await submitFuture;

        expect(fakeApi.voiceCalls, 0);
        expect(await voiceFile.exists(), isFalse);
        expect(await db.craftEntryDao.listActiveEntries(), isEmpty);
      },
    );

    test(
      'startVoiceCapture is blocked while stopMiniEchoAndAssess awaits native stop',
      () async {
        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        final root = await Directory.systemTemp.createTemp(
          'craft_echo_stop_guard_',
        );
        addTearDown(() => deleteTempDir(root));
        final originalPathProvider = PathProviderPlatform.instance;
        PathProviderPlatform.instance = TestPathProvider(root.path);
        addTearDown(() => PathProviderPlatform.instance = originalPathProvider);

        final entry = craftEchoEntry('entry-echo');
        await db.craftEntryDao.insertRow(entry.toRow());

        final stopGate = Completer<void>();
        final echoRecorder = GatedStopFakeMicRecorder(stopGate)
          ..stopResult = () {
            final f = File(p.join(root.path, 'echo_take.wav'))
              ..writeAsBytesSync(buildPcm16Wav(const [100, -100]));
            return f.path;
          };
        final voiceRecorder = FakeMicRecorder();
        var micIndex = 0;

        final container = craftTestContainer(
          db,
          cacheDir: root,
          micFactory: () {
            final rec = micIndex++ == 0 ? echoRecorder : voiceRecorder;
            return MicCaptureSession(recorderFactory: () => rec);
          },
          assessment: SucceedingAssessmentCapability(),
        );
        addTearDown(container.dispose);

        await container.read(authCtrlProvider.future);
        final ctrl = container.read(craftEntriesControllerProvider.notifier);

        await ctrl.startMiniEcho(entry);
        final stopFuture = ctrl.stopMiniEchoAndAssess(entry);
        await pumpEventQueue();

        expect(craftCaptureActive.value, isTrue);
        await ctrl.startVoiceCapture();
        expect(voiceRecorder.startedPaths, isEmpty);
        expect(
          container.read(craftEntriesControllerProvider).isCapturing,
          isFalse,
        );
        expect(
          container.read(craftEntriesControllerProvider).isStartingCapture,
          isFalse,
        );

        stopGate.complete();
        await stopFuture;
        expect(craftCaptureActive.value, isFalse);
      },
    );
  });
}
