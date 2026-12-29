import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:enjoy_player/core/audio/mic_capture_session.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/features/craft/application/craft_capture_coordinator.dart';
import 'package:enjoy_player/features/craft/application/craft_capture_session.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_state.dart';
import 'package:enjoy_player/features/craft/application/craft_session_env.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/domain/craft_failure.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';

import '../../../helpers/fake_mic_recorder.dart';
import '../../../helpers/temp_dir_cleanup.dart';

final class _FakeSessionEnv implements CraftSessionEnv {
  _FakeSessionEnv(this.db, {this.userId = 'u1'})
    : state = const CraftEntriesState();
  @override
  int get accountEpoch => 0;

  final AppDatabase db;
  String? userId;
  bool mounted = true;
  CraftEntriesState state;

  @override
  bool get isMounted => mounted;

  @override
  String? get currentUserId => userId;

  @override
  AppDatabase readDatabase() => db;

  @override
  void patchState(CraftEntriesState Function(CraftEntriesState current) patch) {
    state = patch(state);
  }

  @override
  Future<void> enqueueSync(
    SyncEntityType type,
    String id,
    SyncAction action,
  ) async {}
}

final class _FakeTimer implements Timer {
  _FakeTimer(this.duration, this.callback);

  final Duration duration;
  final void Function() callback;
  bool _active = true;

  void fire() {
    if (!_active) return;
    _active = false;
    callback();
  }

  @override
  int get tick => 0;

  @override
  void cancel() {
    _active = false;
  }

  @override
  bool get isActive => _active;
}

final class _GatedStopRecorder extends FakeMicRecorder {
  _GatedStopRecorder(this.stopGate);

  final Completer<void> stopGate;
  final Completer<void> stopStarted = Completer<void>();

  @override
  Future<String?> stop() async {
    if (!stopStarted.isCompleted) stopStarted.complete();
    await stopGate.future;
    return super.stop();
  }
}

CraftEntryModel _entry(String id) => CraftEntryModel(
  id: id,
  inputKind: CraftInputKind.text,
  inputMode: CraftInputMode.nativeOrMixed,
  sourceText: 'schedule is tight',
  targetLanguage: 'en-US',
  naturalText: 'The timeline is too tight.',
  conciseText: 'Too tight.',
  formalText: 'Our timeline is quite constrained.',
  createdAt: DateTime.utc(2026, 12, 7, 9),
  updatedAt: DateTime.utc(2026, 12, 7, 9),
);

void main() {
  test(
    'voice and Mini-Echo capture are mutually exclusive and respect assessment busy',
    () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final root = await Directory.systemTemp.createTemp('craft_cap_mutex_');
      addTearDown(() => deleteTempDir(root));

      final env = _FakeSessionEnv(db);
      final voiceRec = FakeMicRecorder();
      final echoRec = FakeMicRecorder();
      var recIndex = 0;
      var assessmentBusy = false;
      var captureActive = false;

      final coordinator = CraftCaptureCoordinator(
        env: env,
        newCaptureChannel: () => CraftCaptureSession(
          resolveDirectory: () async => root,
          micFactory: () {
            final rec = recIndex++ == 0 ? voiceRec : echoRec;
            return MicCaptureSession(recorderFactory: () => rec);
          },
        ),
        beforeCapture: () async {},
        publishAmplitude: (_) {},
        publishCaptureActive: (active) => captureActive = active,
        focusEntry: (_) {},
        isAssessmentBusy: () => assessmentBusy,
      );
      addTearDown(coordinator.dispose);

      await coordinator.startVoice();
      expect(coordinator.isBusy, isTrue);
      expect(captureActive, isTrue);
      expect(env.state.isCapturing, isTrue);

      await coordinator.startEcho(_entry('e1'));
      expect(echoRec.startedPaths, isEmpty);
      expect(env.state.recordingEchoEntryId, isNull);

      await coordinator.cancelActive();
      expect(coordinator.isBusy, isFalse);
      expect(captureActive, isFalse);
      expect(env.state.isCapturing, isFalse);

      assessmentBusy = true;
      await coordinator.startEcho(_entry('e1'));
      expect(echoRec.startedPaths, isEmpty);
      expect(env.state.startingEchoEntryId, isNull);

      assessmentBusy = false;
      await coordinator.startEcho(_entry('e1'));
      expect(coordinator.isRecordingEcho('e1'), isTrue);
      expect(captureActive, isTrue);

      await coordinator.startVoice();
      expect(env.state.isCapturing, isFalse);
      expect(coordinator.isRecordingEcho('e1'), isTrue);

      await coordinator.cancelActive();
      expect(coordinator.isBusy, isFalse);
      expect(captureActive, isFalse);
      expect(env.state.recordingEchoEntryId, isNull);
    },
  );

  test(
    '180s limit timer claims in-flight stop on submit and discards on cancel',
    () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final root = await Directory.systemTemp.createTemp('craft_cap_limit_');
      addTearDown(() => deleteTempDir(root));

      final env = _FakeSessionEnv(db);
      final stopGate = Completer<void>();
      final clip = File(p.join(root.path, 'voice_limit.wav'))
        ..writeAsBytesSync(List<int>.filled(256, 5));
      final rec = _GatedStopRecorder(stopGate)..stopResult = () => clip.path;
      final timers = <_FakeTimer>[];
      final submitted = <String>[];

      final coordinator = CraftCaptureCoordinator(
        env: env,
        newCaptureChannel: () => CraftCaptureSession(
          resolveDirectory: () async => root,
          micFactory: () => MicCaptureSession(recorderFactory: () => rec),
        ),
        beforeCapture: () async {},
        publishAmplitude: (_) {},
        publishCaptureActive: (_) {},
        focusEntry: (_) {},
        readTimerFactory: () => (d, cb) {
          final t = _FakeTimer(d, cb);
          timers.add(t);
          return t;
        },
      );
      addTearDown(coordinator.dispose);

      await coordinator.startVoice();
      expect(timers.single.duration, kCraftMaxVoiceDuration);

      timers.single.fire();
      await pumpEventQueue();
      expect(env.state.isVoiceLimitReached, isTrue);
      expect(coordinator.hasCappedOrInFlightStop, isTrue);

      final submitFuture = coordinator.stopAndSubmitVoice((clip) async {
        submitted.add('${clip.originatingUserId}:${clip.path}');
        return false;
      });
      await rec.stopStarted.future;
      stopGate.complete();
      await submitFuture;

      expect(submitted, ['u1:${clip.path}']);
      expect(await clip.exists(), isFalse);
      expect(coordinator.isBusy, isFalse);
      expect(coordinator.hasCappedOrInFlightStop, isFalse);

      final clip2 = File(p.join(root.path, 'voice_limit_2.wav'))
        ..writeAsBytesSync(List<int>.filled(256, 6));
      final rec2 = FakeMicRecorder()..stopResult = () => clip2.path;
      final coordinator2 = CraftCaptureCoordinator(
        env: env,
        newCaptureChannel: () => CraftCaptureSession(
          resolveDirectory: () async => root,
          micFactory: () => MicCaptureSession(recorderFactory: () => rec2),
        ),
        beforeCapture: () async {},
        publishAmplitude: (_) {},
        publishCaptureActive: (_) {},
        focusEntry: (_) {},
        readTimerFactory: () => (d, cb) {
          final t = _FakeTimer(d, cb);
          timers.add(t);
          return t;
        },
      );
      addTearDown(coordinator2.dispose);

      await coordinator2.startVoice();
      timers.last.fire();
      await pumpEventQueue();
      await coordinator2.cancelActive();
      expect(await clip2.exists(), isFalse);
      expect(coordinator2.isBusy, isFalse);
      expect(env.state.failure, isNull);
    },
  );

  test(
    'handleAccountSwitch aborts in-flight stopAndSubmitVoice and stopEcho',
    () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final root = await Directory.systemTemp.createTemp('craft_cap_switch_');
      addTearDown(() => deleteTempDir(root));

      final env = _FakeSessionEnv(db);
      final stopGate1 = Completer<void>();
      final voiceClip = File(p.join(root.path, 'u1_voice.wav'))
        ..writeAsBytesSync(List<int>.filled(256, 3));
      final rec1 = _GatedStopRecorder(stopGate1)
        ..stopResult = () => voiceClip.path;

      final stopGate2 = Completer<void>();
      final echoClip = File(p.join(root.path, 'u1_echo.wav'))
        ..writeAsBytesSync(List<int>.filled(256, 4));
      final rec2 = _GatedStopRecorder(stopGate2)
        ..stopResult = () => echoClip.path;

      var recIndex = 0;
      var submittedCount = 0;

      final coordinator = CraftCaptureCoordinator(
        env: env,
        newCaptureChannel: () => CraftCaptureSession(
          resolveDirectory: () async => root,
          micFactory: () {
            final rec = recIndex++ == 0 ? rec1 : rec2;
            return MicCaptureSession(recorderFactory: () => rec);
          },
        ),
        beforeCapture: () async {},
        publishAmplitude: (_) {},
        publishCaptureActive: (_) {},
        focusEntry: (_) {},
      );
      addTearDown(coordinator.dispose);

      await coordinator.startVoice();
      final voiceSubmit = coordinator.stopAndSubmitVoice((_) async {
        submittedCount++;
        return false;
      });
      await rec1.stopStarted.future;
      env.userId = 'u2';
      coordinator.handleAccountSwitch();
      stopGate1.complete();
      await voiceSubmit;

      expect(submittedCount, 0);
      expect(await voiceClip.exists(), isFalse);
      expect(coordinator.isBusy, isFalse);

      final entry = _entry('e1');
      await coordinator.startEcho(entry);
      final echoStop = coordinator.stopEcho(entry);
      await rec2.stopStarted.future;
      env.userId = 'u1';
      coordinator.handleAccountSwitch();
      stopGate2.complete();
      final captured = await echoStop;

      expect(captured, isNull);
      expect(await echoClip.exists(), isFalse);
      expect(coordinator.isBusy, isFalse);
    },
  );

  test('startVoice sets CraftSignInRequiredFailure when signed out', () async {
    final db = AppDatabase(executor: NativeDatabase.memory());
    addTearDown(db.close);
    final env = _FakeSessionEnv(db, userId: null);
    final coordinator = CraftCaptureCoordinator(
      env: env,
      newCaptureChannel: CraftCaptureSession.new,
      beforeCapture: () async {},
      publishAmplitude: (_) {},
      publishCaptureActive: (_) {},
      focusEntry: (_) {},
    );
    addTearDown(coordinator.dispose);

    await coordinator.startVoice();
    expect(env.state.failure, isA<CraftSignInRequiredFailure>());
    expect(coordinator.isBusy, isFalse);
  });

  test(
    'pause and resume freeze elapsed clock, reschedule remaining cap, and allow keeping file',
    () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final root = await Directory.systemTemp.createTemp('craft_cap_pause_');
      addTearDown(() => deleteTempDir(root));

      var now = DateTime.utc(2026, 12, 29, 10, 0, 0);
      final clip = File(p.join(root.path, 'long_take.wav'))
        ..writeAsBytesSync(List<int>.filled(512, 9));
      final rec = FakeMicRecorder()..stopResult = () => clip.path;
      final timers = <_FakeTimer>[];
      final env = _FakeSessionEnv(db);

      final coordinator = CraftCaptureCoordinator(
        env: env,
        newCaptureChannel: () => CraftCaptureSession(
          resolveDirectory: () async => root,
          micFactory: () => MicCaptureSession(recorderFactory: () => rec),
        ),
        beforeCapture: () async {},
        publishAmplitude: (_) {},
        publishCaptureActive: (_) {},
        focusEntry: (_) {},
        readMaxVoiceDuration: () => const Duration(seconds: 600),
        clock: () => now,
        readTimerFactory: () => (d, cb) {
          final t = _FakeTimer(d, cb);
          timers.add(t);
          return t;
        },
      );
      addTearDown(coordinator.dispose);

      await coordinator.startVoice();
      expect(timers.single.duration, const Duration(seconds: 600));

      now = now.add(const Duration(seconds: 120));
      expect(coordinator.getVoiceElapsedMs(), 120000);

      expect(await coordinator.pauseVoice(), isTrue);
      expect(env.state.isVoicePaused, isTrue);
      expect(timers.single.isActive, isFalse);

      now = now.add(const Duration(seconds: 90));
      expect(coordinator.getVoiceElapsedMs(), 120000);

      expect(await coordinator.resumeVoice(), isTrue);
      expect(env.state.isVoicePaused, isFalse);
      expect(timers, hasLength(2));
      expect(timers.last.duration, const Duration(seconds: 480));

      now = now.add(const Duration(seconds: 80));
      CraftCapturedVoiceClip? captured;
      await coordinator.stopAndSubmitVoice((c) async {
        captured = c;
        return true;
      });
      expect(captured, isNotNull);
      expect(captured!.durationMs, 200000);
      expect(captured!.limitReached, isFalse);
      expect(await clip.exists(), isTrue);
    },
  );
}
