import 'dart:io';

import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:enjoy_player/core/analytics/analytics_events.dart';
import 'package:enjoy_player/core/audio/mic_recorder.dart';
import 'package:enjoy_player/core/audio/recording_preview_player.dart';
import 'package:enjoy_player/core/audio/recording_preview_player_provider.dart';
import 'package:enjoy_player/core/echo/echo_region_key.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/features/player/application/media_analysis_input_provider.dart';
import 'package:enjoy_player/features/shadow_reading/application/echo_practice_session.dart';
import 'package:enjoy_player/features/shadow_reading/application/recording_assessment_controller.dart';
import 'package:enjoy_player/features/shadow_reading/application/recording_input_device_controller.dart';
import 'package:enjoy_player/features/shadow_reading/application/shadow_take_providers.dart';
import 'package:enjoy_player/features/shadow_reading/application/shadow_take_store.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/shadow_reading_panel.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';

import '../../../helpers/fake_mic_recorder.dart';
import '../../../helpers/temp_dir_cleanup.dart';

class _NoopInputDeviceCtrl extends RecordingInputDeviceCtrl {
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

class _FakePreviewPlayer implements RecordingPreviewPlayback {
  @override
  String? get loadedPath => null;

  @override
  Stream<bool> get playing => const Stream<bool>.empty();

  @override
  Stream<Duration> get position => const Stream<Duration>.empty();

  @override
  Stream<Duration> get duration => const Stream<Duration>.empty();

  @override
  Future<void> play(String path) async {}

  @override
  Future<void> seek(Duration position) async {}

  @override
  Future<void> playClip(String path, Duration start, Duration end) async {}

  @override
  Future<void> playOrPauseTake(String path) async {}

  @override
  Future<void> stop() async {}

  @override
  Future<void> dispose() async {}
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

class _SpyAssessmentController extends RecordingAssessmentController {
  _SpyAssessmentController(this.onRun);

  final void Function(RecordingRow row) onRun;

  @override
  RecordingAssessmentUiState build(String recordingId) =>
      RecordingAssessmentUiState.idle;

  @override
  Future<RecordingAssessmentOutcome> run(RecordingRow row) async {
    onRun(row);
    return RecordingAssessmentFailure(
      RecordingAssessmentFailureKind.noRecording,
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late Directory tempDir;
  late FakeMicRecorder recorder;
  late _FakePreviewPlayer preview;

  setUp(() async {
    db = AppDatabase(executor: NativeDatabase.memory());
    tempDir = await Directory.systemTemp.createTemp('panel_single_consume');
    recorder = FakeMicRecorder();
    preview = _FakePreviewPlayer();
  });

  tearDown(() async {
    await db.close();
    deleteTempDir(tempDir);
  });

  testWidgets(
    'two simultaneously mounted ShadowReadingPanels run assessment and show notice only once',
    (tester) async {
      const loopRegion = EchoRegionKey(
        targetType: 'Video',
        targetId: 'm-loop',
        startMs: 0,
        durationMs: 2000,
        referenceText: 'loop line',
        language: 'en',
      );
      const sheetRegion = EchoRegionKey(
        targetType: 'Audio',
        targetId: 'm-vocab',
        startMs: 1000,
        durationMs: 2000,
        referenceText: 'vocab line',
        language: 'en',
      );

      final now = DateTime.utc(2026, 1, 1);
      await db.recordingDao.insertRow(
        RecordingRow(
          id: 'take-loop',
          targetType: loopRegion.targetType,
          targetId: loopRegion.targetId,
          referenceStart: loopRegion.startMs,
          referenceDuration: loopRegion.durationMs,
          referenceText: loopRegion.referenceText,
          language: loopRegion.language,
          duration: 1000,
          createdAt: now,
          updatedAt: now,
        ),
      );
      await db.recordingDao.insertRow(
        RecordingRow(
          id: 'take-sheet',
          targetType: sheetRegion.targetType,
          targetId: sheetRegion.targetId,
          referenceStart: sheetRegion.startMs,
          referenceDuration: sheetRegion.durationMs,
          referenceText: sheetRegion.referenceText,
          language: sheetRegion.language,
          duration: 1000,
          createdAt: now,
          updatedAt: now,
        ),
      );

      final assessedIds = <String>[];
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          recordingPreviewPlayerProvider.overrideWithValue(preview),
          recordingInputDeviceCtrlProvider.overrideWith(
            _NoopInputDeviceCtrl.new,
          ),
          mediaAnalysisInputProvider('m-loop').overrideWith((ref) => null),
          mediaAnalysisInputProvider('m-vocab').overrideWith((ref) => null),
          shadowTakeStoreFactoryProvider.overrideWithValue(
            _TestStoreFactory(
              db: db,
              enqueueSync: (SyncEntityType _, String _, SyncAction _) async {},
              recorderFactory: () => recorder,
              takeDirectory: tempDir,
            ),
          ),
          recordingAssessmentControllerProvider('take-loop').overrideWith(
            () => _SpyAssessmentController((r) => assessedIds.add(r.id)),
          ),
          recordingAssessmentControllerProvider('take-sheet').overrideWith(
            () => _SpyAssessmentController((r) => assessedIds.add(r.id)),
          ),
        ],
      );
      addTearDown(container.dispose);

      final scheme = ColorScheme.fromSeed(seedColor: Colors.blue);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            theme: ThemeData(
              colorScheme: scheme,
              extensions: [EnjoyThemeTokens.build(scheme)],
            ),
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            routerConfig: GoRouter(
              initialLocation: '/',
              routes: [
                GoRoute(
                  path: '/',
                  builder: (_, _) => const Scaffold(
                    body: Column(
                      children: [
                        ShadowReadingPanel(
                          region: EchoRegionKey(
                            targetId: 'm-loop',
                            targetType: 'Video',
                            language: 'en',
                            startMs: 0,
                            durationMs: 2000,
                            referenceText: 'loop line',
                          ),
                          echoActive: true,
                          takesRowInLoop: true,
                        ),
                        ShadowReadingPanel(
                          region: EchoRegionKey(
                            targetId: 'm-vocab',
                            targetType: 'Audio',
                            language: 'en',
                            startMs: 1000,
                            durationMs: 2000,
                            referenceText: 'vocab line',
                          ),
                          echoActive: true,
                          analyticsSurface: AnalyticsEvents.surfaceFlashcard,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      final session = container.read(echoPracticeSessionProvider.notifier);
      session.requestAssessment();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(assessedIds, ['take-sheet']);
      expect(find.byType(SnackBar), findsOneWidget);

      final panelContext = tester.element(
        find.byType(ShadowReadingPanel).first,
      );
      ScaffoldMessenger.of(panelContext).clearSnackBars();
      await tester.pump();

      recorder.permissionGranted = false;
      await session.toggleRecording();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      final l10n = AppLocalizations.of(panelContext)!;
      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.text(l10n.shadowRecordingMicDenied), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(Duration.zero);
    },
  );
}
