import 'package:drift/native.dart';
import 'package:enjoy_player/core/audio/recording_preview_player.dart';
import 'package:enjoy_player/core/audio/recording_preview_player_provider.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/data/subtitle/transcript_line.dart';
import 'package:enjoy_player/features/player/application/echo_mode_provider.dart';
import 'package:enjoy_player/features/player/application/player_controller.dart';
import 'package:enjoy_player/features/player/domain/playback_session.dart';
import 'package:enjoy_player/features/settings/application/karaoke_highlight_settings.dart';
import 'package:enjoy_player/features/shadow_reading/application/echo_practice_session.dart';
import 'package:enjoy_player/features/shadow_reading/application/shadow_take_providers.dart';
import 'package:enjoy_player/features/transcript/application/transcript_blur_mode_provider.dart';
import 'package:enjoy_player/features/transcript/application/transcript_line_recording_counts_provider.dart';
import 'package:enjoy_player/features/transcript/application/transcript_lines_provider.dart';
import 'package:enjoy_player/features/transcript/presentation/echo_loop_brackets.dart';
import 'package:enjoy_player/features/transcript/presentation/echo_loop_recording_progress.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_echo_region_merged_card.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_word_ipa_layer.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/transcript_settings_overrides.dart';

class _KaraokeHighlightOff extends KaraokeHighlightSettings {
  @override
  Future<bool> build() async => false;
}

class _BlurModeOn extends TranscriptBlurMode {
  @override
  bool build() => true;
}

void main() {
  testWidgets('echo card lays out inside a scrollable', (tester) async {
    const lines = [
      TranscriptLine(text: 'First echo line', startMs: 0, durationMs: 1000),
      TranscriptLine(text: 'Second echo line', startMs: 1000, durationMs: 1000),
    ];
    const echo = EchoState(
      active: true,
      startLineIndex: 0,
      endLineIndex: 1,
      startTimeSeconds: -1,
      endTimeSeconds: -1,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          transcriptLineRecordingCountsProvider(
            'media-1',
          ).overrideWithValue(const {}),
          karaokeHighlightSettingsProvider.overrideWith(
            _KaraokeHighlightOff.new,
          ),
          ...transcriptWordPracticeOffOverrides(),
        ],
        child: MaterialApp(
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ListView(
              children: const [
                EchoRegionMergedCard(
                  mediaId: 'media-1',
                  lines: lines,
                  echo: echo,
                  activeCueIndex: 0,
                  secondaryLines: [],
                ),
              ],
            ),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('First echo line'), findsOneWidget);
    expect(find.text('Second echo line'), findsOneWidget);
  });

  testWidgets('loop lines keep take counts in semantics, no gutter', (
    tester,
  ) async {
    const lines = [
      TranscriptLine(text: 'First echo line', startMs: 0, durationMs: 1000),
      TranscriptLine(text: 'Second echo line', startMs: 1000, durationMs: 1000),
    ];
    const echo = EchoState(
      active: true,
      startLineIndex: 0,
      endLineIndex: 1,
      startTimeSeconds: -1,
      endTimeSeconds: -1,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          transcriptLineRecordingCountsProvider(
            'media-1',
          ).overrideWithValue({0: 2}),
          karaokeHighlightSettingsProvider.overrideWith(
            _KaraokeHighlightOff.new,
          ),
          ...transcriptWordPracticeOffOverrides(),
        ],
        child: MaterialApp(
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ListView(
              children: const [
                EchoRegionMergedCard(
                  mediaId: 'media-1',
                  lines: lines,
                  echo: echo,
                  activeCueIndex: 0,
                  secondaryLines: [],
                ),
              ],
            ),
          ),
        ),
      ),
    );

    expect(
      find.byWidgetPredicate((w) {
        final decoration = w is Container ? w.decoration : null;
        return decoration is BoxDecoration &&
            decoration.shape == BoxShape.circle;
      }),
      findsNothing,
      reason:
          'loop lines carry no gutter chrome; the section gutter shows '
          'the loop start once',
    );
  });

  testWidgets('loop block frames with corner brackets, no pills inside', (
    tester,
  ) async {
    const lines = [
      TranscriptLine(text: 'First echo line', startMs: 0, durationMs: 1000),
      TranscriptLine(text: 'Second echo line', startMs: 1000, durationMs: 1000),
      TranscriptLine(text: 'Third echo line', startMs: 2000, durationMs: 1000),
    ];
    const echo = EchoState(
      active: true,
      startLineIndex: 1,
      endLineIndex: 1,
      startTimeSeconds: -1,
      endTimeSeconds: -1,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          transcriptLineRecordingCountsProvider(
            'media-1',
          ).overrideWithValue(const {}),
          karaokeHighlightSettingsProvider.overrideWith(
            _KaraokeHighlightOff.new,
          ),
          ...transcriptWordPracticeOffOverrides(),
        ],
        child: MaterialApp(
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ListView(
              children: const [
                EchoRegionMergedCard(
                  mediaId: 'media-1',
                  lines: lines,
                  echo: echo,
                  activeCueIndex: 1,
                  secondaryLines: [],
                ),
              ],
            ),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(
      find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is EchoLoopBrackets,
      ),
      findsOneWidget,
      reason: 'the loop is framed by the you corner brackets',
    );
    expect(find.text('Earlier line'), findsNothing);
    expect(find.text('Later line'), findsNothing);
    expect(find.text('LOOP · LINE 2 · 0.0 S'), findsOneWidget);
  });

  testWidgets('loop label reads the line span for multi-line loops', (
    tester,
  ) async {
    const lines = [
      TranscriptLine(text: 'First echo line', startMs: 0, durationMs: 1000),
      TranscriptLine(text: 'Second echo line', startMs: 1000, durationMs: 1000),
    ];
    const echo = EchoState(
      active: true,
      startLineIndex: 0,
      endLineIndex: 1,
      startTimeSeconds: -1,
      endTimeSeconds: -1,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          transcriptLineRecordingCountsProvider(
            'media-1',
          ).overrideWithValue(const {}),
          karaokeHighlightSettingsProvider.overrideWith(
            _KaraokeHighlightOff.new,
          ),
          ...transcriptWordPracticeOffOverrides(),
        ],
        child: MaterialApp(
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ListView(
              children: const [
                EchoRegionMergedCard(
                  mediaId: 'media-1',
                  lines: lines,
                  echo: echo,
                  activeCueIndex: 0,
                  secondaryLines: [],
                ),
              ],
            ),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('LOOP · LINES 1–2 · 0.0 S'), findsOneWidget);
  });

  testWidgets(
    'recording mounts pulse dot and loop progress, no ticker assert',
    (tester) async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      const lines = [
        TranscriptLine(text: 'First echo line', startMs: 0, durationMs: 1000),
      ];
      const echo = EchoState(
        active: true,
        startLineIndex: 0,
        endLineIndex: 0,
        startTimeSeconds: 1,
        endTimeSeconds: 3,
      );
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          deviceGlobalAppDatabaseProvider.overrideWithValue(db),
          recordingPreviewPlayerProvider.overrideWithValue(_IdlePreview()),
          transcriptLineRecordingCountsProvider(
            'media-1',
          ).overrideWithValue(const {}),
          karaokeHighlightSettingsProvider.overrideWith(
            _KaraokeHighlightOff.new,
          ),
          ...transcriptWordPracticeOffOverrides(),
          echoPracticeSessionProvider.overrideWith(_RecordingSessionActive.new),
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
                    lines: lines,
                    echo: echo,
                    activeCueIndex: 0,
                    secondaryLines: [],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));

      expect(tester.takeException(), isNull);
      expect(find.byType(EchoRecordingPulseDot), findsOneWidget);
      expect(find.text('RECORDING TAKE 1'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    },
  );

  testWidgets(
    'Dictate mode mounts DictationBand and DictationPanel with shared recording takes',
    (tester) async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      const lines = [
        TranscriptLine(
          text: 'First dictation line',
          startMs: 0,
          durationMs: 1000,
        ),
      ];
      const echo = EchoState(
        active: true,
        startLineIndex: 0,
        endLineIndex: 0,
        startTimeSeconds: 0,
        endTimeSeconds: 1,
      );
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          deviceGlobalAppDatabaseProvider.overrideWithValue(db),
          recordingPreviewPlayerProvider.overrideWithValue(_IdlePreview()),
          transcriptLineRecordingCountsProvider(
            'media-1',
          ).overrideWithValue(const {}),
          audioPracticeOverride(),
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
                    lines: lines,
                    echo: echo,
                    activeCueIndex: 0,
                    secondaryLines: [],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('DICTATION — LISTEN & RETELL'), findsOneWidget);
      expect(find.text('First dictation line'), findsNothing);
      expect(find.text('Record retelling'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    },
  );

  testWidgets(
    'Dictate mode renders DictationList with seeded history and updates on new row',
    (tester) async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);

      final now = DateTime.utc(2026, 1, 1, 12, 0, 0);
      await db.dictationDao.insertRow(
        DictationRow(
          id: 'dict-1',
          targetType: 'Audio',
          targetId: 'media-1',
          referenceStartMs: 0,
          referenceDurationMs: 1000,
          referenceText: 'First dictation line',
          language: 'en',
          userInput: 'first dictation line',
          accuracy: 100,
          correctWords: 3,
          missedWords: 0,
          extraWords: 0,
          createdAt: now,
          updatedAt: now,
        ),
      );

      const lines = [
        TranscriptLine(
          text: 'First dictation line',
          startMs: 0,
          durationMs: 1000,
        ),
      ];
      const echo = EchoState(
        active: true,
        startLineIndex: 0,
        endLineIndex: 0,
        startTimeSeconds: 0,
        endTimeSeconds: 1,
      );
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          deviceGlobalAppDatabaseProvider.overrideWithValue(db),
          recordingPreviewPlayerProvider.overrideWithValue(_IdlePreview()),
          transcriptLineRecordingCountsProvider(
            'media-1',
          ).overrideWithValue(const {}),
          audioPracticeOverride(),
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
                    lines: lines,
                    echo: echo,
                    activeCueIndex: 0,
                    secondaryLines: [],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(find.text('Previous dictations (1)'), findsOneWidget);

      await db.dictationDao.insertRow(
        DictationRow(
          id: 'dict-2',
          targetType: 'Audio',
          targetId: 'media-1',
          referenceStartMs: 0,
          referenceDurationMs: 1000,
          referenceText: 'First dictation line',
          language: 'en',
          userInput: 'first line',
          accuracy: 67,
          correctWords: 2,
          missedWords: 1,
          extraWords: 0,
          createdAt: now.add(const Duration(minutes: 5)),
          updatedAt: now.add(const Duration(minutes: 5)),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(find.text('Previous dictations (2)'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 50));

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    },
  );

  testWidgets(
    'scored-take lookup uses the chrome-derived target type and language',
    (tester) async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final queries = <EchoRegionRecordingsQuery>[];
      const lines = [
        TranscriptLine(text: 'First echo line', startMs: 0, durationMs: 1000),
      ];
      const echo = EchoState(
        active: true,
        startLineIndex: 0,
        endLineIndex: 0,
        startTimeSeconds: 1,
        endTimeSeconds: 3,
      );
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          deviceGlobalAppDatabaseProvider.overrideWithValue(db),
          recordingPreviewPlayerProvider.overrideWithValue(_IdlePreview()),
          transcriptLineRecordingCountsProvider(
            'media-1',
          ).overrideWithValue(const {}),
          karaokeHighlightSettingsProvider.overrideWith(
            _KaraokeHighlightOff.new,
          ),
          ...transcriptWordPracticeOffOverrides(),
          echoRegionRecordingsProvider.overrideWith((ref, query) {
            queries.add(query);
            return Stream.value(const <RecordingRow>[]).asBroadcastStream();
          }),
        ],
      );
      addTearDown(container.dispose);
      container
          .read(playerControllerProvider.notifier)
          .publishSession(
            PlaybackSession(
              mediaId: 'media-1',
              dexieTargetType: 'Video',
              mediaType: 'video',
              mediaTitle: 'Video media',
              durationSeconds: 100,
              currentTimeSeconds: 1,
              currentSegmentIndex: 0,
              language: 'ja',
              startedAt: DateTime.utc(2026, 1, 1),
              lastActiveAt: DateTime.utc(2026, 1, 1),
            ),
          );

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
                    lines: lines,
                    echo: echo,
                    activeCueIndex: 0,
                    secondaryLines: [],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(queries.single.targetType, 'Video');
      expect(queries.single.language, 'ja');
      expect(queries.single.echoStartMs, 1000);
      expect(queries.single.echoEndMs, 3000);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    },
  );

  testWidgets(
    'EchoLoopBrackets sits inside a RepaintBoundary isolated from recording ticks',
    (tester) async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      const lines = [TranscriptLine(text: 'One', startMs: 0, durationMs: 2000)];
      const echo = EchoState(
        active: true,
        startLineIndex: 0,
        endLineIndex: 0,
        startTimeSeconds: 0,
        endTimeSeconds: 2,
      );
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          deviceGlobalAppDatabaseProvider.overrideWithValue(db),
          recordingPreviewPlayerProvider.overrideWithValue(_IdlePreview()),
          transcriptLineRecordingCountsProvider(
            'media-1',
          ).overrideWithValue(const {}),
          karaokeHighlightSettingsProvider.overrideWith(
            _KaraokeHighlightOff.new,
          ),
          ...transcriptWordPracticeOffOverrides(),
          echoPracticeSessionProvider.overrideWith(_RecordingSessionActive.new),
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
                    lines: lines,
                    echo: echo,
                    activeCueIndex: 0,
                    secondaryLines: [],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      final bracketsCustomPaint = find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is EchoLoopBrackets,
      );
      expect(bracketsCustomPaint, findsOneWidget);
      final bracketsBoundary = find.ancestor(
        of: bracketsCustomPaint,
        matching: find.byType(RepaintBoundary),
      );
      expect(bracketsBoundary, findsWidgets);
      final bracketLayer = tester
          .renderObject(bracketsBoundary.first)
          .debugLayer;

      final progressBoundary = find.ancestor(
        of: find.byType(EchoLoopRecordingProgress),
        matching: find.byType(RepaintBoundary),
      );
      expect(progressBoundary, findsWidgets);
      final progressLayer = tester
          .renderObject(progressBoundary.first)
          .debugLayer;
      expect(bracketLayer, isNotNull);
      expect(progressLayer, isNotNull);
      expect(identical(bracketLayer, progressLayer), isFalse);

      await tester.pump(const Duration(milliseconds: 250));
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    },
  );
  testWidgets('wavy underlines update immediately when a take is scored', (
    tester,
  ) async {
    final db = AppDatabase(executor: NativeDatabase.memory());
    addTearDown(db.close);
    final now = DateTime.utc(2026, 1, 1);
    await db.recordingDao.insertRow(
      RecordingRow(
        id: 'take-1',
        targetType: 'Audio',
        targetId: 'media-1',
        referenceStart: 0,
        referenceDuration: 1000,
        referenceText: 'First echo line',
        language: 'en',
        duration: 900,
        md5: null,
        audioUrl: null,
        pronunciationScore: null,
        assessmentJson: null,
        localPath: '/tmp/take-1.wav',
        syncStatus: 'local',
        serverUpdatedAt: null,
        createdAt: now,
        updatedAt: now,
      ),
    );
    const lines = [
      TranscriptLine(
        text: 'First echo line',
        startMs: 0,
        durationMs: 1000,
        timeline: [
          TranscriptWord(text: 'First', startMs: 0, durationMs: 300),
          TranscriptWord(
            text: 'echo',
            startMs: 300,
            durationMs: 300,
            phones: [TranscriptPhone(phone: 'ɛ', text: 'ɛ')],
          ),
          TranscriptWord(text: 'line', startMs: 600, durationMs: 400),
        ],
      ),
    ];
    const echo = EchoState(
      active: true,
      startLineIndex: 0,
      endLineIndex: 0,
      startTimeSeconds: 0,
      endTimeSeconds: 1,
    );
    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        deviceGlobalAppDatabaseProvider.overrideWithValue(db),
        recordingPreviewPlayerProvider.overrideWithValue(_IdlePreview()),
        transcriptLinesForMediaProvider(
          'media-1',
        ).overrideWith((ref) => Stream.value(lines)),
        transcriptLineRecordingCountsProvider(
          'media-1',
        ).overrideWithValue(const {}),
        karaokeHighlightSettingsProvider.overrideWith(_KaraokeHighlightOff.new),
        audioPracticeOverride(),
        ...transcriptIpaOverlayOnOverrides(),
      ],
    );
    addTearDown(container.dispose);
    container
        .read(echoModeProvider.notifier)
        .activate(
          startLineIndex: 0,
          endLineIndex: 0,
          startTimeSeconds: 0,
          endTimeSeconds: 1,
        );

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
                  lines: lines,
                  echo: echo,
                  activeCueIndex: 0,
                  secondaryLines: [],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    bool hasWavyUnderline() {
      for (final richText in tester.widgetList<RichText>(
        find.byType(RichText),
      )) {
        if (richText.text.style?.decorationStyle == TextDecorationStyle.wavy) {
          return true;
        }
        var found = false;
        richText.text.visitChildren((span) {
          if (span is TextSpan &&
              span.style?.decorationStyle == TextDecorationStyle.wavy) {
            found = true;
            return false;
          }
          return true;
        });
        if (found) return true;
      }
      return false;
    }

    expect(hasWavyUnderline(), isFalse);

    await db.recordingDao.updateAssessment(
      id: 'take-1',
      pronunciationScore: 65,
      assessmentJson:
          '{"RecognitionStatus":"Success","NBest":[{"Words":[{"Word":"echo","PronunciationAssessment":{"AccuracyScore":65,"ErrorType":"Mispronunciation"}}]}]}',
      updatedAt: now.add(const Duration(seconds: 5)),
    );
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump();
    await tester.pump();

    expect(
      tester
          .widget<TranscriptAlignedWords>(find.byType(TranscriptAlignedWords))
          .wavyWordIndexes,
      {1},
    );
    expect(hasWavyUnderline(), isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}

class _RecordingSessionActive extends EchoPracticeSession {
  @override
  EchoPracticeSessionState build() =>
      const EchoPracticeSessionState(phase: EchoRecordingPhase.recording);
}

class _IdlePreview extends Fake implements RecordingPreviewPlayback {
  @override
  Stream<bool> get playing => const Stream.empty();

  @override
  String? get loadedPath => null;
}
