import 'dart:async';
import 'package:drift/drift.dart' show Value;
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:enjoy_player/core/analytics/analytics.dart';
import 'package:enjoy_player/core/analytics/analytics_events.dart';
import 'package:enjoy_player/core/analytics/analytics_provider.dart';
import 'package:enjoy_player/core/audio/mic_recorder.dart';
import 'package:enjoy_player/core/audio/recording_preview_player.dart';
import 'package:enjoy_player/core/audio/recording_preview_player_provider.dart';
import 'package:enjoy_player/core/echo/echo_region_key.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/features/dictation/application/dictation_providers.dart';
import 'package:enjoy_player/features/player/application/echo_mode_provider.dart';
import 'package:enjoy_player/features/player/application/media_analysis_input_provider.dart';
import 'package:enjoy_player/features/player/application/player_controller.dart';
import 'package:enjoy_player/features/player/domain/playback_session.dart';
import 'package:enjoy_player/features/shadow_reading/application/echo_practice_session.dart';
import 'package:enjoy_player/features/shadow_reading/application/recording_input_device_controller.dart';
import 'package:enjoy_player/features/shadow_reading/application/shadow_take_providers.dart';
import 'package:enjoy_player/features/shadow_reading/application/shadow_take_store.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';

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

  void setSession(PlaybackSession? next) {
    state = next;
  }
}

class _FakePreviewPlayer implements RecordingPreviewPlayback {
  String? _loaded;
  final playOrPauseCalls = <String>[];
  var stopCalls = 0;
  bool throwOnPlay = false;

  @override
  String? get loadedPath => _loaded;

  @override
  Stream<bool> get playing => const Stream<bool>.empty();

  @override
  Stream<Duration> get position => const Stream<Duration>.empty();

  @override
  Stream<Duration> get duration => const Stream<Duration>.empty();

  @override
  Future<void> play(String path) async {
    _loaded = File(path).absolute.path;
  }

  @override
  Future<void> seek(Duration position) async {}

  @override
  Future<void> playClip(String path, Duration start, Duration end) async {}

  @override
  Future<void> playOrPauseTake(String path) async {
    playOrPauseCalls.add(path);
    if (throwOnPlay) throw StateError('play failed');
    _loaded = File(path).absolute.path;
  }

  @override
  Future<void> stop() async {
    stopCalls++;
    _loaded = null;
  }

  @override
  Future<void> dispose() async {}
}

class _SpyAnalytics implements Analytics {
  final events = <(String, Map<String, Object>?)>[];

  @override
  void capture(String name, {Map<String, Object>? properties}) {
    events.add((name, properties));
  }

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

class _GatedPermissionRecorder extends FakeMicRecorder {
  final Completer<bool> permissionGate = Completer<bool>();

  @override
  Future<bool> hasPermission() => permissionGate.future;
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

Uint8List _silentWavBytes() => buildPcm16Wav(List.filled(320, 0));

EchoRegionKey _region({
  String targetId = 'media-1',
  int startMs = 0,
  int durationMs = 2000,
  String text = 'hello world',
}) => EchoRegionKey(
  targetType: 'Audio',
  targetId: targetId,
  startMs: startMs,
  durationMs: durationMs,
  referenceText: text,
  language: 'en',
);

PlaybackSession _audioSession() => PlaybackSession(
  mediaId: 'media-1',
  dexieTargetType: 'Audio',
  mediaType: 'audio',
  mediaTitle: 'Test',
  durationSeconds: 30,
  currentTimeSeconds: 0,
  currentSegmentIndex: 0,
  language: 'en',
  startedAt: DateTime(2026),
  lastActiveAt: DateTime(2026),
);

void main() {
  late AppDatabase db;
  late Directory tempDir;
  late FakeMicRecorder recorder;
  late _FakePreviewPlayer preview;
  late _SpyAnalytics analytics;
  late _TestPlayerController playerCtrl;
  late List<(EchoRegionKey, RecordingRow)> dispatchedTakes;
  late Future<void> Function(SyncEntityType, String, SyncAction) enqueueSync;

  setUp(() async {
    db = AppDatabase(executor: NativeDatabase.memory());
    tempDir = await Directory.systemTemp.createTemp('echo_practice_session');
    recorder = FakeMicRecorder();
    preview = _FakePreviewPlayer();
    analytics = _SpyAnalytics();
    playerCtrl = _TestPlayerController();
    dispatchedTakes = [];
    enqueueSync = (_, _, _) async {};
  });

  tearDown(() async {
    await db.close();
    deleteTempDir(tempDir);
  });

  ProviderContainer makeContainer({
    MicRecorder Function()? recorderFactory,
    Future<void> Function(SyncEntityType, String, SyncAction)? onSync,
  }) {
    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        recordingInputDeviceCtrlProvider.overrideWith(_TestInputDeviceCtrl.new),
        recordingPreviewPlayerProvider.overrideWithValue(preview),
        analyticsProvider.overrideWithValue(analytics),
        playerControllerProvider.overrideWith(() => playerCtrl),
        mediaAnalysisInputProvider('media-1').overrideWith((ref) => null),
        mediaAnalysisInputProvider('media-2').overrideWith((ref) => null),
        dictationVoiceTakeDispatcherProvider.overrideWithValue((
          region,
          row,
        ) async {
          dispatchedTakes.add((region, row));
        }),
        shadowTakeStoreFactoryProvider.overrideWithValue(
          _TestStoreFactory(
            db: db,
            enqueueSync: onSync ?? enqueueSync,
            recorderFactory: recorderFactory ?? () => recorder,
            takeDirectory: tempDir,
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  test(
    'capture snapshots region and dictate mode across mid-save changes',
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
      final r1 = _region(startMs: 0, durationMs: 1000, text: 'line one');
      final r2 = _region(startMs: 1000, durationMs: 1000, text: 'line two');
      final token = Object();

      session.bindTarget(
        token: token,
        region: r1,
        dictate: true,
        analyticsSurface: AnalyticsEvents.surfaceShadowReading,
        keepAliveWithPlayerEcho: true,
      );

      recorder.stopResult = () {
        final path = recorder.startedPaths.single;
        File(path).writeAsBytesSync(_loudWavBytes());
        return path;
      };

      await session.toggleRecording();
      expect(
        container.read(echoPracticeSessionProvider).phase,
        EchoRecordingPhase.recording,
      );

      final stopFuture = session.toggleRecording();
      await saveEntered.future;

      session.bindTarget(
        token: token,
        region: r2,
        dictate: false,
        analyticsSurface: AnalyticsEvents.surfaceShadowReading,
        keepAliveWithPlayerEcho: true,
      );
      releaseSave.complete();
      await stopFuture;

      expect(dispatchedTakes, hasLength(1));
      expect(dispatchedTakes.single.$1, r1);
      expect(
        container.read(echoPracticeSessionProvider).selectedTakeId,
        isNull,
      );
    },
  );

  test('cancelRecording discards recording and pending capture', () async {
    final container = makeContainer();
    final session = container.read(echoPracticeSessionProvider.notifier);
    session.bindTarget(
      token: Object(),
      region: _region(),
      dictate: false,
      analyticsSurface: AnalyticsEvents.surfaceShadowReading,
      keepAliveWithPlayerEcho: false,
    );

    await session.toggleRecording();
    expect(
      container.read(echoPracticeSessionProvider).isRecordingActive,
      isTrue,
    );
    await session.cancelRecording();
    expect(
      container.read(echoPracticeSessionProvider).isRecordingActive,
      isFalse,
    );
    expect(recorder.stopCalls, 1);

    final slowRecorder = _GatedPermissionRecorder();
    final container2 = makeContainer(recorderFactory: () => slowRecorder);
    final session2 = container2.read(echoPracticeSessionProvider.notifier);
    session2.bindTarget(
      token: Object(),
      region: _region(),
      dictate: false,
      analyticsSurface: AnalyticsEvents.surfaceShadowReading,
      keepAliveWithPlayerEcho: false,
    );
    final startFuture = session2.toggleRecording();
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(
      container2.read(echoPracticeSessionProvider).phase,
      EchoRecordingPhase.pendingPermission,
    );

    await session2.cancelRecording();
    expect(
      container2.read(echoPracticeSessionProvider).phase,
      EchoRecordingPhase.idle,
    );
    slowRecorder.permissionGate.complete(true);
    await startFuture;
    expect(slowRecorder.stopCalls, 1);
  });

  test(
    'deleteTake stops matching preview, deletes row, clears selection',
    () async {
      final container = makeContainer();
      final session = container.read(echoPracticeSessionProvider.notifier);
      final r = _region();
      session.bindTarget(
        token: Object(),
        region: r,
        dictate: false,
        analyticsSurface: AnalyticsEvents.surfaceShadowReading,
        keepAliveWithPlayerEcho: false,
      );

      final wav = File('${tempDir.path}/take-del.wav')
        ..writeAsBytesSync(_loudWavBytes());
      final now = DateTime.utc(2026, 1, 1);
      final row = RecordingRow(
        id: 'take-del',
        targetType: r.targetType,
        targetId: r.targetId,
        referenceStart: r.startMs,
        referenceDuration: r.durationMs,
        referenceText: r.referenceText,
        language: r.language,
        duration: 1000,
        md5: null,
        audioUrl: null,
        pronunciationScore: null,
        assessmentJson: null,
        localPath: wav.path,
        syncStatus: 'local',
        serverUpdatedAt: null,
        createdAt: now,
        updatedAt: now,
      );
      await db.recordingDao.insertRow(row);
      await preview.play(wav.path);
      session.selectTake(row.id);

      await session.deleteTake(row);
      expect(preview.stopCalls, 1);
      expect(await db.recordingDao.getById('take-del'), isNull);
      expect(
        container.read(echoPracticeSessionProvider).selectedTakeId,
        isNull,
      );
    },
  );

  test(
    'fetchSelectedTake does not return stale empty cache after persist',
    () async {
      final container = makeContainer();
      final session = container.read(echoPracticeSessionProvider.notifier);
      final r = _region();
      session.bindTarget(
        token: Object(),
        region: r,
        dictate: false,
        analyticsSurface: AnalyticsEvents.surfaceShadowReading,
        keepAliveWithPlayerEcho: false,
      );

      expect(await session.fetchSelectedTake(), isNull);

      recorder.stopResult = () {
        final path = recorder.startedPaths.single;
        File(path).writeAsBytesSync(_loudWavBytes());
        return path;
      };
      await session.toggleRecording();
      await session.toggleRecording();

      final sel = await session.fetchSelectedTake();
      expect(sel, isNotNull);
      await session.playOrPauseSelectedTake();
      expect(preview.playOrPauseCalls, [sel!.localPath!]);
    },
  );

  test('selected scored take wins, otherwise use newest scored take', () {
    final r = _region();
    final now = DateTime.utc(2026);
    final row = RecordingRow(
      id: 'take-del',
      targetType: r.targetType,
      targetId: r.targetId,
      referenceStart: r.startMs,
      referenceDuration: r.durationMs,
      referenceText: r.referenceText,
      language: r.language,
      duration: 1000,
      md5: null,
      audioUrl: null,
      pronunciationScore: null,
      assessmentJson: null,
      localPath: null,
      syncStatus: 'local',
      serverUpdatedAt: null,
      createdAt: now,
      updatedAt: now,
    );

    final first = row.copyWith(id: 'a', assessmentJson: const Value('{}'));
    final second = first.copyWith(id: 'b');
    expect(scoredTakeForRegion([first, second], 'b'), second);
    expect(scoredTakeForRegion([row, first, second], row.id), first);
    expect(scoredTakeForRegion([first, second], null), first);
    expect(scoredTakeForRegion([row], null), isNull);
  });
  test('take selection, pitch toggle, hide, and assessment tick', () {
    final container = makeContainer();
    final session = container.read(echoPracticeSessionProvider.notifier);
    final r1 = _region(startMs: 0, durationMs: 1000, text: 'one');
    final r2 = _region(startMs: 1000, durationMs: 1000, text: 'two');
    final token = Object();

    session.bindTarget(
      token: token,
      region: r1,
      dictate: false,
      analyticsSurface: AnalyticsEvents.surfaceShadowReading,
      keepAliveWithPlayerEcho: true,
    );
    session.selectTake('t1');
    expect(container.read(echoPracticeSessionProvider).selectedTakeId, 't1');

    session.bindTarget(
      token: token,
      region: r1,
      dictate: true,
      analyticsSurface: AnalyticsEvents.surfaceShadowReading,
      keepAliveWithPlayerEcho: true,
    );
    expect(container.read(echoPracticeSessionProvider).selectedTakeId, 't1');

    session.bindTarget(
      token: token,
      region: r2,
      dictate: false,
      analyticsSurface: AnalyticsEvents.surfaceShadowReading,
      keepAliveWithPlayerEcho: true,
    );
    expect(container.read(echoPracticeSessionProvider).selectedTakeId, isNull);

    session.togglePitchContour();
    expect(
      container.read(echoPracticeSessionProvider).pitchContourVisible,
      isTrue,
    );
    session.hidePitchContour();
    expect(
      container.read(echoPracticeSessionProvider).pitchContourVisible,
      isFalse,
    );

    session.requestAssessment();
    expect(
      container.read(echoPracticeSessionProvider).assessmentRequestTick,
      1,
    );
  });

  test(
    'emits notices for micDenied, silentTake, fileNotFound, saveFailed, playbackFailed',
    () async {
      final container = makeContainer();
      final session = container.read(echoPracticeSessionProvider.notifier);
      session.bindTarget(
        token: Object(),
        region: _region(),
        dictate: false,
        analyticsSurface: AnalyticsEvents.surfaceShadowReading,
        keepAliveWithPlayerEcho: false,
      );

      recorder.permissionGranted = false;
      await session.toggleRecording();
      expect(
        container.read(echoPracticeSessionProvider).feedback?.notice,
        const EchoPracticeNotice(kind: EchoPracticeNoticeKind.micDenied),
      );

      recorder.permissionGranted = true;
      recorder.stopResult = () => '${tempDir.path}/missing.wav';
      await session.toggleRecording();
      await session.toggleRecording();
      expect(
        container.read(echoPracticeSessionProvider).feedback?.notice,
        const EchoPracticeNotice(kind: EchoPracticeNoticeKind.fileNotFound),
      );

      recorder.stopResult = () {
        final path = recorder.startedPaths.last;
        File(path).writeAsBytesSync(_silentWavBytes());
        return path;
      };
      await session.toggleRecording();
      await session.toggleRecording();
      expect(
        container.read(echoPracticeSessionProvider).feedback?.notice,
        const EchoPracticeNotice(kind: EchoPracticeNoticeKind.silentTake),
      );

      recorder.startError = StateError('boom');
      await session.toggleRecording();
      expect(
        container.read(echoPracticeSessionProvider).feedback?.notice.kind,
        EchoPracticeNoticeKind.saveFailed,
      );

      preview.throwOnPlay = true;
      await session.playOrPauseTake('/tmp/any.wav');
      expect(
        container.read(echoPracticeSessionProvider).feedback?.notice,
        const EchoPracticeNotice(kind: EchoPracticeNoticeKind.playbackFailed),
      );
    },
  );

  test('player-bound session clears when player session clears', () async {
    final container = makeContainer();
    container.read(playerControllerProvider);
    playerCtrl.setSession(_audioSession());
    container
        .read(echoModeProvider.notifier)
        .activate(
          startLineIndex: 0,
          endLineIndex: 0,
          startTimeSeconds: 0,
          endTimeSeconds: 2,
        );
    final session = container.read(echoPracticeSessionProvider.notifier);
    final token = Object();
    session.bindTarget(
      token: token,
      region: _region(),
      dictate: false,
      analyticsSurface: AnalyticsEvents.surfaceShadowReading,
      keepAliveWithPlayerEcho: true,
    );
    await session.toggleRecording();
    expect(
      container.read(echoPracticeSessionProvider).isRecordingActive,
      isTrue,
    );

    await session.releaseTarget(token);
    expect(
      container.read(echoPracticeSessionProvider).isRecordingActive,
      isTrue,
    );

    playerCtrl.setSession(null);
    await Future<void>.delayed(Duration.zero);
    expect(
      container.read(echoPracticeSessionProvider).isRecordingActive,
      isFalse,
    );
    expect(container.read(echoPracticeSessionProvider).activeRegion, isNull);
  });

  test(
    'consumeAssessmentTick and consumeFeedback allow one claim per signal and respect active token',
    () async {
      final container = makeContainer();
      final session = container.read(echoPracticeSessionProvider.notifier);
      final tokenA = Object();
      final tokenB = Object();

      expect(session.consumeAssessmentTick(0), isFalse);
      expect(session.consumeFeedback(0), isFalse);

      session.bindTarget(
        token: tokenA,
        region: _region(text: 'one'),
        dictate: false,
        analyticsSurface: AnalyticsEvents.surfaceShadowReading,
        keepAliveWithPlayerEcho: true,
      );
      session.bindTarget(
        token: tokenB,
        region: _region(text: 'two'),
        dictate: false,
        analyticsSurface: AnalyticsEvents.surfaceFlashcard,
        keepAliveWithPlayerEcho: false,
      );

      session.requestAssessment();
      final tick = container
          .read(echoPracticeSessionProvider)
          .assessmentRequestTick;
      expect(tick, 1);
      expect(session.consumeAssessmentTick(tick, token: tokenA), isFalse);
      expect(session.consumeAssessmentTick(tick, token: tokenB), isTrue);
      expect(session.consumeAssessmentTick(tick, token: tokenB), isFalse);
      expect(session.consumeAssessmentTick(tick), isFalse);

      recorder.permissionGranted = false;
      await session.toggleRecording();
      final seq = container.read(echoPracticeSessionProvider).feedback!.seq;
      expect(session.consumeFeedback(seq, token: tokenA), isFalse);
      expect(session.consumeFeedback(seq, token: tokenB), isTrue);
      expect(session.consumeFeedback(seq, token: tokenB), isFalse);
      expect(session.consumeFeedback(seq), isFalse);

      await session.releaseTarget(tokenB);
      container.read(playerControllerProvider);
      playerCtrl.setSession(_audioSession());
      container
          .read(echoModeProvider.notifier)
          .activate(
            startLineIndex: 0,
            endLineIndex: 0,
            startTimeSeconds: 0,
            endTimeSeconds: 2,
          );
      session.bindTarget(
        token: tokenA,
        region: _region(text: 'one'),
        dictate: false,
        analyticsSurface: AnalyticsEvents.surfaceShadowReading,
        keepAliveWithPlayerEcho: true,
      );
      await session.releaseTarget(tokenA);
      await session.toggleRecording();
      final fallbackSeq = container
          .read(echoPracticeSessionProvider)
          .feedback!
          .seq;
      expect(fallbackSeq, greaterThan(seq));
      expect(session.consumeFeedback(fallbackSeq), isTrue);
      expect(session.consumeFeedback(fallbackSeq), isFalse);
    },
  );
}
