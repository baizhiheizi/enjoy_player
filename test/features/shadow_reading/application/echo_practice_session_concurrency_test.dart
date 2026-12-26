import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:enjoy_player/core/analytics/analytics.dart';
import 'package:enjoy_player/core/analytics/analytics_events.dart';
import 'package:enjoy_player/core/analytics/analytics_provider.dart';
import 'package:enjoy_player/core/audio/mic_recorder.dart';
import 'package:enjoy_player/core/audio/recording_preview_player_provider.dart';
import 'package:enjoy_player/core/echo/echo_region_key.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/features/dictation/application/dictation_providers.dart';
import 'package:enjoy_player/features/player/application/media_analysis_input_provider.dart';
import 'package:enjoy_player/features/player/application/player_controller.dart';
import 'package:enjoy_player/features/player/domain/playback_session.dart';
import 'package:enjoy_player/features/shadow_reading/application/echo_practice_session.dart';
import 'package:enjoy_player/features/shadow_reading/application/recording_input_device_controller.dart';
import 'package:enjoy_player/features/shadow_reading/application/shadow_take_providers.dart';
import 'package:enjoy_player/features/shadow_reading/application/shadow_take_store.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_mic_recorder.dart';
import '../../../helpers/temp_dir_cleanup.dart';

class _TestInputDeviceCtrl extends RecordingInputDeviceCtrl {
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

class _TestPlayerController extends PlayerController {
  @override
  PlaybackSession? build() => null;
}

class _NoopAnalytics implements Analytics {
  @override
  void capture(String name, {Map<String, Object>? properties}) {}

  @override
  void screen(String name) {}

  @override
  void identify(String userId, {Map<String, Object>? userProperties}) {}

  @override
  void reset() {}

  @override
  void setEnabled(bool enabled) {}

  @override
  Future<T> flag<T extends Object>({
    required String key,
    required T fallback,
  }) async => fallback;

  @override
  Future<void> flush() async {}
}

class _TestStoreFactory extends ShadowTakeStoreFactory {
  _TestStoreFactory({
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
  }) => super.call(
    recorderFactory: this.recorderFactory,
    takeDirectory: this.takeDirectory,
  );
}

Uint8List _loudWavBytes() => buildPcm16Wav(List.filled(320, 4000));

EchoRegionKey _region() => const EchoRegionKey(
  targetType: 'Audio',
  targetId: 'media-1',
  startMs: 0,
  durationMs: 2000,
  referenceText: 'hello world',
  language: 'en',
);

void main() {
  late AppDatabase db;
  late Directory tempDir;
  late FakeMicRecorder recorder;

  setUp(() async {
    db = AppDatabase(executor: NativeDatabase.memory());
    tempDir = await Directory.systemTemp.createTemp('echo_concurrency_test');
    recorder = FakeMicRecorder();
  });

  tearDown(() async {
    await db.close();
    deleteTempDir(tempDir);
  });

  ProviderContainer makeContainer({
    Future<void> Function(SyncEntityType, String, SyncAction)? onSync,
  }) {
    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        recordingInputDeviceCtrlProvider.overrideWith(_TestInputDeviceCtrl.new),
        analyticsProvider.overrideWithValue(_NoopAnalytics()),
        playerControllerProvider.overrideWith(_TestPlayerController.new),
        mediaAnalysisInputProvider('media-1').overrideWith((ref) => null),
        dictationVoiceTakeDispatcherProvider.overrideWithValue((_, _) async {}),
        shadowTakeStoreFactoryProvider.overrideWithValue(
          _TestStoreFactory(
            db: db,
            enqueueSync: onSync ?? (_, _, _) async {},
            recorderFactory: () => recorder,
            takeDirectory: tempDir,
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    container.listen(echoPracticeSessionProvider, (_, _) {});
    container.listen(recordingPreviewPlayerProvider, (_, _) {});
    return container;
  }

  test(
    're-entrant toggleRecording while stopAndPersist awaits does not restart',
    () async {
      final saveEntered = Completer<void>();
      final releaseSave = Completer<void>();
      final container = makeContainer(
        onSync: (_, _, _) async {
          saveEntered.complete();
          await releaseSave.future;
        },
      );
      final session = container.read(echoPracticeSessionProvider.notifier);
      session.bindTarget(
        token: Object(),
        region: _region(),
        dictate: false,
        analyticsSurface: AnalyticsEvents.surfaceShadowReading,
        keepAliveWithPlayerEcho: true,
      );

      recorder.stopResult = () {
        final path = recorder.startedPaths.last;
        File(path).writeAsBytesSync(_loudWavBytes());
        return path;
      };

      await session.toggleRecording();
      expect(recorder.startedPaths, hasLength(1));
      expect(
        container.read(echoPracticeSessionProvider).phase,
        EchoRecordingPhase.recording,
      );

      final stopFuture = session.toggleRecording();
      await saveEntered.future;

      await session.toggleRecording();
      expect(recorder.startedPaths, hasLength(1));
      expect(
        container.read(echoPracticeSessionProvider).phase,
        EchoRecordingPhase.idle,
      );

      releaseSave.complete();
      await stopFuture;

      await session.toggleRecording();
      expect(recorder.startedPaths, hasLength(2));
      expect(
        container.read(echoPracticeSessionProvider).phase,
        EchoRecordingPhase.recording,
      );
    },
  );

  test(
    'invalidate resets consumed feedback sequence so new notices can be claimed',
    () async {
      final container = makeContainer();
      final session = container.read(echoPracticeSessionProvider.notifier);
      final token = Object();
      session.bindTarget(
        token: token,
        region: _region(),
        dictate: false,
        analyticsSurface: AnalyticsEvents.surfaceShadowReading,
        keepAliveWithPlayerEcho: false,
      );

      recorder.permissionGranted = false;
      await session.toggleRecording();
      final firstSeq = container
          .read(echoPracticeSessionProvider)
          .feedback!
          .seq;
      expect(firstSeq, 1);
      expect(session.consumeFeedback(firstSeq, token: token), isTrue);

      container.invalidate(echoPracticeSessionProvider);
      final rebuilt = container.read(echoPracticeSessionProvider.notifier);
      final nextToken = Object();
      rebuilt.bindTarget(
        token: nextToken,
        region: _region(),
        dictate: false,
        analyticsSurface: AnalyticsEvents.surfaceShadowReading,
        keepAliveWithPlayerEcho: false,
      );
      await rebuilt.toggleRecording();
      final rebuiltSeq = container
          .read(echoPracticeSessionProvider)
          .feedback!
          .seq;
      expect(rebuiltSeq, 1);
      expect(rebuilt.consumeFeedback(rebuiltSeq, token: nextToken), isTrue);
    },
  );

  test(
    'fetchSelectedTake resolves selection updated while recordings refetch',
    () async {
      final region = _region();
      final query = EchoRegionRecordingsQuery.of(region);
      final refetchStarted = Completer<void>();
      final releaseRefetch = Completer<List<RecordingRow>>();
      final now = DateTime.utc(2026, 1, 1);
      RecordingRow makeTake(String id) => RecordingRow(
        id: id,
        targetType: region.targetType,
        targetId: region.targetId,
        referenceStart: region.startMs,
        referenceDuration: region.durationMs,
        referenceText: region.referenceText,
        language: region.language,
        duration: 1000,
        md5: null,
        audioUrl: null,
        pronunciationScore: null,
        assessmentJson: null,
        localPath: '${tempDir.path}/$id.wav',
        syncStatus: 'local',
        serverUpdatedAt: null,
        createdAt: now,
        updatedAt: now,
      );

      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          recordingInputDeviceCtrlProvider.overrideWith(
            _TestInputDeviceCtrl.new,
          ),
          analyticsProvider.overrideWithValue(_NoopAnalytics()),
          playerControllerProvider.overrideWith(_TestPlayerController.new),
          mediaAnalysisInputProvider('media-1').overrideWith((ref) => null),
          dictationVoiceTakeDispatcherProvider.overrideWithValue(
            (_, _) async {},
          ),
          echoRegionRecordingsOnceProvider(query).overrideWith((ref) {
            if (!refetchStarted.isCompleted) refetchStarted.complete();
            return releaseRefetch.future;
          }),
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
      container.listen(echoPracticeSessionProvider, (_, _) {});
      container.listen(recordingPreviewPlayerProvider, (_, _) {});

      final session = container.read(echoPracticeSessionProvider.notifier);
      session.bindTarget(
        token: Object(),
        region: region,
        dictate: false,
        analyticsSurface: AnalyticsEvents.surfaceShadowReading,
        keepAliveWithPlayerEcho: false,
      );
      session.selectTake('take-1');

      final pending = session.fetchSelectedTake();
      await refetchStarted.future;
      session.selectTake('take-2');
      releaseRefetch.complete([makeTake('take-1'), makeTake('take-2')]);

      final selected = await pending;
      expect(selected?.id, 'take-2');
    },
  );
}
