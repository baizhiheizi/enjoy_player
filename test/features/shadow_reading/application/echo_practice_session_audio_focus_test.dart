import 'dart:async';
import 'dart:io';

import 'package:audio_session/audio_session.dart';
import 'package:drift/native.dart';
import 'package:enjoy_player/core/audio/audio_focus_coordinator.dart';
import 'package:enjoy_player/core/audio/mic_recorder.dart';
import 'package:enjoy_player/core/echo/echo_region_key.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/features/player/application/media_analysis_input_provider.dart';
import 'package:enjoy_player/features/shadow_reading/application/echo_practice_session.dart';
import 'package:enjoy_player/features/shadow_reading/application/recording_input_device_controller.dart';
import 'package:enjoy_player/features/shadow_reading/application/shadow_take_providers.dart';
import 'package:enjoy_player/features/shadow_reading/application/shadow_take_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_mic_recorder.dart';
import '../../../helpers/temp_dir_cleanup.dart';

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
  Future<void> dispose() async {}

  Future<void> close() async {
    await interruptionsController.close();
    await noisyController.close();
  }
}

final class _TestInputDeviceCtrl extends RecordingInputDeviceCtrl {
  @override
  Future<RecordingInputDeviceState> build() async =>
      const RecordingInputDeviceState(
        devices: [],
        selectedId: null,
        persistedId: null,
      );

  @override
  Future<void> refresh() async {}
}

final class _TestStoreFactory extends ShadowTakeStoreFactory {
  const _TestStoreFactory({
    required super.db,
    required super.enqueueSync,
    required this.recorderFactory,
    required this.takeDirectory,
  });

  final MicRecorder Function() recorderFactory;
  final Directory takeDirectory;

  @override
  ShadowTakeStore call({
    MicRecorder Function()? recorderFactory,
    Directory? takeDirectory,
  }) => ShadowTakeStore(
    db: db,
    enqueueSync: enqueueSync,
    recorderFactory: this.recorderFactory,
    takeDirectory: this.takeDirectory,
  );
}

void main() {
  test(
    'EchoPracticeSession acquires capture focus before start and restores playback on stop',
    () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      final tempDir = await Directory.systemTemp.createTemp('echo_focus_test_');
      final session = _FakeAudioSession();
      final coordinator = AudioFocusCoordinator(sessionAdapter: session);
      addTearDown(() async {
        await coordinator.dispose();
        await session.close();
        await db.close();
        deleteTempDir(tempDir);
      });

      var lessonPauses = 0;
      coordinator.registerLesson(
        Object(),
        AudioFocusClientCallbacks(pause: () => lessonPauses++),
      );

      final recorder = FakeMicRecorder();
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          audioFocusCoordinatorProvider.overrideWithValue(coordinator),
          recordingInputDeviceCtrlProvider.overrideWith(
            _TestInputDeviceCtrl.new,
          ),
          mediaAnalysisInputProvider('media-focus').overrideWith((ref) => null),
          shadowTakeStoreFactoryProvider.overrideWithValue(
            _TestStoreFactory(
              db: db,
              enqueueSync: (_, _, _) async {},
              recorderFactory: () => recorder,
              takeDirectory: tempDir,
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(echoPracticeSessionProvider.notifier);
      notifier.bindTarget(
        token: Object(),
        region: const EchoRegionKey(
          targetType: 'Video',
          targetId: 'media-focus',
          startMs: 0,
          durationMs: 1000,
          referenceText: 'hello',
          language: 'en-US',
        ),
        dictate: false,
        analyticsSurface: 'test',
        keepAliveWithPlayerEcho: false,
      );

      await notifier.toggleRecording();
      expect(lessonPauses, 1);
      expect(coordinator.isCapturing, isTrue);
      expect(session.events, ['configureRecording', 'setActive(true)']);

      await notifier.toggleRecording();
      expect(coordinator.isCapturing, isFalse);
      expect(session.events, [
        'configureRecording',
        'setActive(true)',
        'setActive(false)',
        'configurePlayback',
      ]);
    },
  );
}
