import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:enjoy_player/core/audio/mic_recorder.dart';
import 'package:enjoy_player/core/audio/recording_preview_player.dart';
import 'package:enjoy_player/core/audio/recording_preview_player_provider.dart';
import 'package:enjoy_player/core/echo/echo_state.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/domain/transcript_line.dart';
import 'package:enjoy_player/features/ai/application/ai_capability_providers.dart';
import 'package:enjoy_player/features/ai/domain/capabilities/asr_capability.dart';
import 'package:enjoy_player/features/ai/domain/models/asr_request.dart';
import 'package:enjoy_player/features/ai/domain/models/asr_result.dart';
import 'package:enjoy_player/features/dictation/domain/dictation_models.dart';
import 'package:enjoy_player/features/dictation/presentation/dictation_band.dart';
import 'package:enjoy_player/features/dictation/presentation/dictation_panel.dart';
import 'package:enjoy_player/features/player/application/display_position_provider.dart';
import 'package:enjoy_player/features/player/application/media_analysis_input_provider.dart';
import 'package:enjoy_player/features/shadow_reading/application/echo_practice_session.dart';
import 'package:enjoy_player/features/shadow_reading/application/recording_input_device_controller.dart';
import 'package:enjoy_player/features/shadow_reading/application/shadow_take_providers.dart';
import 'package:enjoy_player/features/shadow_reading/application/shadow_take_store.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/shadow_reading_panel.dart';
import 'package:enjoy_player/features/transcript/application/karaoke_highlight_settings.dart';
import 'package:enjoy_player/features/transcript/application/transcript_blur_mode_provider.dart';
import 'package:enjoy_player/features/transcript/application/transcript_line_recording_counts_provider.dart';
import 'package:enjoy_player/features/transcript/presentation/echo_loop_brackets.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_echo_region_merged_card.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_line_tile.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record/record.dart';

import '../../helpers/fake_mic_recorder.dart';
import '../../helpers/temp_dir_cleanup.dart';
import '../../helpers/transcript_settings_overrides.dart';

class _InputDevices extends RecordingInputDeviceCtrl {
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

class _DelayedSaveFactory extends ShadowTakeStoreFactory {
  _DelayedSaveFactory({
    required super.db,
    required super.enqueueSync,
    required this.directory,
    required this.recorder,
  });

  final Directory directory;
  final FakeMicRecorder recorder;

  @override
  ShadowTakeStore call({
    MicRecorder Function()? recorderFactory,
    Directory? takeDirectory,
  }) => super.call(recorderFactory: () => recorder, takeDirectory: directory);
}

class _RetellRecorder extends FakeMicRecorder {
  final started = Completer<void>();

  @override
  Future<void> start(RecordConfig config, {required String path}) async {
    await super.start(config, path: path);
    started.complete();
  }
}

class _RetellAsr implements AsrCapability {
  final requests = <AsrRequest>[];

  @override
  Future<AsrResult> transcribe(AsrRequest request) async {
    requests.add(request);
    return const AsrResult(text: 'First echo line');
  }
}

class _IdlePreview extends Fake implements RecordingPreviewPlayback {
  @override
  Stream<bool> get playing => const Stream.empty();
}

class _KaraokeHighlightOff extends KaraokeHighlightSettings {
  @override
  Future<bool> build() async => false;
}

class _BlurModeOn extends TranscriptBlurMode {
  @override
  bool build() => true;
}

const _lines = [
  TranscriptLine(text: 'First echo line', startMs: 0, durationMs: 1000),
];

const _echo = EchoState(
  active: true,
  startLineIndex: 0,
  endLineIndex: 0,
  startTimeSeconds: 0,
  endTimeSeconds: 1,
);

CustomPainter _loopBracketsPainter(WidgetTester tester) => tester
    .widget<CustomPaint>(
      find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is EchoLoopBrackets,
      ),
    )
    .painter!;

int _activeDictationWordIndex(WidgetTester tester) {
  final decorations = [
    for (final element
        in find
            .descendant(
              of: find.byType(DictationBand),
              matching: find.byWidgetPredicate(
                (w) => w is Container && w.decoration is ShapeDecoration,
              ),
            )
            .evaluate())
      (element.widget as Container).decoration! as ShapeDecoration,
  ];
  return decorations.indexWhere((d) {
    final shape = d.shape;
    return shape is OutlinedBorder && shape.side != BorderSide.none;
  });
}

int _bandPlaybackMs(WidgetTester tester) =>
    tester.widget<DictationBand>(find.byType(DictationBand)).currentPlaybackMs;

Future<void> _pumpTick(WidgetTester tester) async {
  await tester.pump();
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  await tester.pump();
}

void main() {
  for (final startedInDictate in [true, false]) {
    testWidgets(
      startedInDictate
          ? 'a Dictate take keeps its starting loop across a delayed save'
          : 'an Echo take does not transcribe when Dictate opens during save',
      (tester) async {
        await tester.runAsync(() async {
          final db = AppDatabase(executor: NativeDatabase.memory());
          addTearDown(db.close);
          final directory = Directory.systemTemp.createTempSync(
            'dictate-retell-',
          );
          addTearDown(() => deleteTempDir(directory));
          final saveEntered = Completer<String>();
          final releaseSave = Completer<void>();
          final asr = _RetellAsr();
          final recorder = _RetellRecorder();
          recorder.stopResult = () {
            final path = recorder.startedPaths.single;
            File(path).writeAsBytesSync(buildPcm16Wav(List.filled(160, 3000)));
            return path;
          };

          final container = ProviderContainer(
            overrides: [
              audioPracticeOverride(),
              appDatabaseProvider.overrideWithValue(db),
              deviceGlobalAppDatabaseProvider.overrideWithValue(db),
              displayPositionProvider.overrideWith(
                (ref) => const Stream.empty(),
              ),
              transcriptLineRecordingCountsProvider('media-1')
                  .overrideWithValue({}),
              karaokeHighlightSettingsProvider.overrideWith(
                _KaraokeHighlightOff.new,
              ),
              recordingInputDeviceCtrlProvider.overrideWith(_InputDevices.new),
              recordingPreviewPlayerProvider.overrideWithValue(_IdlePreview()),
              mediaAnalysisInputProvider('media-1').overrideWith((ref) => null),
              asrCapabilityProvider.overrideWithValue(asr),
              shadowTakeStoreFactoryProvider.overrideWithValue(
                _DelayedSaveFactory(
                  db: db,
                  directory: directory,
                  recorder: recorder,
                  enqueueSync: (_, id, _) {
                    saveEntered.complete(id);
                    return releaseSave.future;
                  },
                ),
              ),
              ...transcriptWordPracticeOffOverrides(),
            ],
          );
          addTearDown(container.dispose);

          final blurMode = container.read(transcriptBlurModeProvider.notifier);
          if (startedInDictate) blurMode.activate();

          Future<void> show(List<TranscriptLine> lines, EchoState echo) =>
              tester.pumpWidget(
                UncontrolledProviderScope(
                  container: container,
                  child: MaterialApp(
                    localizationsDelegates: appLocalizationsDelegates,
                    supportedLocales: AppLocalizations.supportedLocales,
                    home: Scaffold(
                      body: ListView(
                        children: [
                          EchoRegionMergedCard(
                            mediaId: 'media-1',
                            lines: lines,
                            echo: echo,
                            activeCueIndex: echo.startLineIndex,
                            secondaryLines: const [],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );

          await show(_lines, _echo);
          expect(
            find.byType(DictationBand),
            startedInDictate ? findsOneWidget : findsNothing,
          );
          final panel = tester.state(find.byType(ShadowReadingPanel));
          final session = container.read(echoPracticeSessionProvider.notifier);
          unawaited(session.toggleRecording());
          await recorder.started.future.timeout(const Duration(seconds: 3));
          await tester.pump();
          expect(recorder.startedPaths, hasLength(1));

          const nextEcho = EchoState(
            active: true,
            startLineIndex: 1,
            endLineIndex: 1,
            startTimeSeconds: 1,
            endTimeSeconds: 2,
          );
          const bothLines = [
            ..._lines,
            TranscriptLine(
              text: 'Next echo line',
              startMs: 1000,
              durationMs: 1000,
            ),
          ];
          if (startedInDictate) await show(bothLines, nextEcho);
          expect(tester.state(find.byType(ShadowReadingPanel)), same(panel));

          unawaited(session.toggleRecording());
          final id = await saveEntered.future.timeout(
            const Duration(seconds: 3),
          );
          final take = (await db.recordingDao.getById(id))!;
          expect(take.referenceStart, 0);
          expect(take.referenceDuration, 1000);
          expect(take.referenceText, 'First echo line');
          expect(asr.requests, isEmpty);

          blurMode.toggle();
          await tester.pump();
          expect(
            find.byType(DictationBand),
            startedInDictate ? findsNothing : findsOneWidget,
          );
          expect(tester.state(find.byType(ShadowReadingPanel)), same(panel));

          if (startedInDictate) {
            final persisted = db.dictationDao
                .watchByTarget('Audio', 'media-1')
                .firstWhere((rows) => rows.isNotEmpty);
            releaseSave.complete();
            final attempt = (await persisted.timeout(
              const Duration(seconds: 3),
            )).single;
            expect(attempt.referenceStartMs, 0);
            expect(attempt.referenceDurationMs, 1000);
            expect(attempt.referenceText, 'First echo line');
            expect(asr.requests.single.language, 'en');
          } else {
            final savedTakeSelected = Completer<void>();
            final selection = container.listen(
              echoPracticeSessionProvider.select((s) => s.selectedTakeId),
              (_, selected) {
                if (selected == id) savedTakeSelected.complete();
              },
            );
            addTearDown(selection.close);
            releaseSave.complete();
            await savedTakeSelected.future.timeout(const Duration(seconds: 3));
            await tester.pump();
            expect(
              tester
                  .widget<DictationPanel>(find.byType(DictationPanel))
                  .state
                  .status,
              DictationAttemptStatus.idle,
            );
            expect(asr.requests, isEmpty);
            expect(
              await db.dictationDao.watchByTarget('Audio', 'media-1').first,
              isEmpty,
            );
          }

          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump(const Duration(seconds: 1));
        });
      },
    );
  }

  testWidgets(
    'a playback tick repaints the dictation band without rebuilding the card',
    (tester) async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final positions = StreamController<Duration>.broadcast();
      addTearDown(positions.close);

      final container = ProviderContainer(
        overrides: [
          audioPracticeOverride(),
          appDatabaseProvider.overrideWithValue(db),
          deviceGlobalAppDatabaseProvider.overrideWithValue(db),
          displayPositionProvider.overrideWith((ref) => positions.stream),
          transcriptLineRecordingCountsProvider('media-1')
              .overrideWithValue(const {}),
          transcriptBlurModeProvider.overrideWith(_BlurModeOn.new),
          karaokeHighlightSettingsProvider.overrideWith(
            _KaraokeHighlightOff.new,
          ),
          ...transcriptWordPracticeOffOverrides(),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: ListView(
                children: const [
                  EchoRegionMergedCard(
                    mediaId: 'media-1',
                    lines: _lines,
                    echo: _echo,
                    activeCueIndex: 0,
                    secondaryLines: [],
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      positions.add(const Duration(milliseconds: 100));
      await _pumpTick(tester);

      expect(_bandPlaybackMs(tester), 100);
      expect(_activeDictationWordIndex(tester), 0);

      final bracketsBefore = _loopBracketsPainter(tester);
      final tilesBefore = transcriptTileBuildCount;

      positions.add(const Duration(milliseconds: 500));
      await _pumpTick(tester);

      expect(
        identical(_loopBracketsPainter(tester), bracketsBefore),
        isTrue,
        reason:
            'the card constructs a fresh EchoLoopBrackets on every build, so '
            'an identical painter proves it did not rebuild on the tick',
      );
      expect(
        transcriptTileBuildCount,
        tilesBefore,
        reason: 'the cached line tiles do not rebuild on a position tick',
      );
      expect(_bandPlaybackMs(tester), 500);
      expect(_activeDictationWordIndex(tester), 1);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    },
  );
}
