import 'package:drift/native.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/data/api/services/ai/media_highlights_api.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/data/db/settings_keys.dart';
import 'package:enjoy_player/data/db/video_row_for_media_provider.dart';
import 'package:enjoy_player/domain/subtitle/transcript_display_readiness.dart';
import 'package:enjoy_player/domain/transcript_line.dart';
import 'package:enjoy_player/features/player/application/display_position_provider.dart';
import 'package:enjoy_player/features/player/application/echo_mode_provider.dart';
import 'package:enjoy_player/features/player/application/loop_clip_export_availability.dart';
import 'package:enjoy_player/features/player/application/player_state_providers.dart';
import 'package:enjoy_player/features/player/presentation/widgets/player_more_menu.dart';
import 'package:enjoy_player/features/transcript/application/all_transcripts_provider.dart';
import 'package:enjoy_player/features/transcript/application/tap_reveal_hold_provider.dart';
import 'package:enjoy_player/features/transcript/application/transcript_blur_mode_provider.dart';
import 'package:enjoy_player/features/transcript/application/transcript_display_readiness_provider.dart';
import 'package:enjoy_player/features/transcript/application/transcript_enrichment_controller.dart';
import 'package:enjoy_player/features/transcript/application/transcript_fetch_controller.dart';
import 'package:enjoy_player/features/transcript/application/transcript_line_recording_counts_provider.dart';
import 'package:enjoy_player/features/transcript/application/transcript_lines_provider.dart';
import 'package:enjoy_player/features/transcript/application/transcript_playback_highlight_provider.dart';
import 'package:enjoy_player/features/transcript/domain/transcript_fetch_status.dart';
import 'package:enjoy_player/features/transcript/presentation/echo_loop_recording_progress.dart';
import 'package:enjoy_player/features/transcript/presentation/highlight_card.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_echo_loop_edge_row.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_editor_line_card.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_empty_state.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_panel.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_scrollable_list.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_tile_text.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_word_ipa_layer.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/transcript_settings_overrides.dart';

ThemeData _theme() {
  final scheme = ColorScheme.fromSeed(seedColor: Colors.blue);
  return ThemeData(
    colorScheme: scheme,
    extensions: [EnjoyThemeTokens.build(scheme)],
  );
}

void main() {
  testWidgets(
    'TranscriptAlignedWords dims inactive words to defaultColor even when wordStyle carries color',
    (tester) async {
      const dimColor = Color(0xFF8899AA);
      const brightColor = Color(0xFF112233);
      await tester.pumpWidget(
        MaterialApp(
          theme: _theme(),
          home: const Scaffold(
            body: TranscriptAlignedWords(
              words: [
                TranscriptWord(
                  text: 'hello',
                  phones: [TranscriptPhone(text: 'h', phone: 'h')],
                ),
              ],
              wordStyle: TextStyle(fontSize: 18, color: brightColor),
              ipaStyle: TextStyle(fontSize: 12, color: dimColor),
              defaultColor: dimColor,
              emphasize: false,
              selectable: true,
            ),
          ),
        ),
      );
      await tester.pump();

      final textWidget = tester.widget<Text>(find.text('hello'));
      expect(textWidget.style?.color, dimColor);
    },
  );

  testWidgets(
    'TranscriptTileText paints wavy underlines without IPA and dims inactive secondary',
    (tester) async {
      final theme = _theme();
      final tok = theme.extension<EnjoyThemeTokens>()!;
      const line = TranscriptLine(
        text: 'We still need details',
        startMs: 4000,
        durationMs: 3000,
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: transcriptWordPracticeOffOverrides(),
          child: MaterialApp(
            theme: theme,
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: TranscriptTileText(
                line: line,
                mediaId: 'm-wavy',
                primaryPlain: line.text,
                secondaryText: '我们还需要细节',
                lineFg: tok.ink3,
                focused: false,
                isActive: false,
                selectable: false,
                useAligned: false,
                isRevealed: true,
                loopActive: false,
                inLens: false,
                lensDistance: 0,
                wavyWordIndexes: const {2},
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final richTexts = tester.widgetList<RichText>(find.byType(RichText));
      final primary = richTexts.firstWhere(
        (r) => r.text.toPlainText() == 'We still need details',
      );
      final leaves = <TextSpan>[];
      void collect(TextSpan span) {
        if (span.children == null || span.children!.isEmpty) {
          leaves.add(span);
          return;
        }
        for (final child in span.children!) {
          if (child is TextSpan) collect(child);
        }
      }

      collect(primary.text as TextSpan);
      final wavy = leaves.firstWhere((s) => s.text == 'need');
      expect(wavy.style?.decoration, TextDecoration.underline);
      expect(wavy.style?.decorationStyle, TextDecorationStyle.wavy);
      expect(wavy.style?.decorationColor, tok.you);

      final secondary = richTexts.firstWhere(
        (r) => r.text.toPlainText() == '我们还需要细节',
      );
      final secondaryLeaves = <TextSpan>[];
      void collectSecondary(TextSpan span) {
        if (span.children == null || span.children!.isEmpty) {
          secondaryLeaves.add(span);
          return;
        }
        for (final child in span.children!) {
          if (child is TextSpan) collectSecondary(child);
        }
      }

      collectSecondary(secondary.text as TextSpan);
      expect(
        secondaryLeaves.single.style?.color,
        tok.ink3.withValues(alpha: 0.78),
      );
    },
  );

  testWidgets(
    'TranscriptScrollableList focuses cue 0 when position is before first cue',
    (tester) async {
      tester.view.physicalSize = const Size(390, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      const lines = [
        TranscriptLine(
          text: 'First spoken line',
          startMs: 4000,
          durationMs: 2000,
        ),
        TranscriptLine(
          text: 'Second spoken line',
          startMs: 7000,
          durationMs: 2000,
        ),
      ];
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ...transcriptWordPracticeOffOverrides(),
            activeCueIndexProvider('m-ready').overrideWithValue(-1),
            displayPositionProvider.overrideWith(
              (ref) => Stream.value(Duration.zero),
            ),
            playerIsPlayingProvider.overrideWith((ref) => Stream.value(false)),
            secondaryTranscriptLinesForMediaProvider('m-ready')
                .overrideWith((ref) => Stream.value(const <TranscriptLine>[])),
            transcriptLineRecordingCountsProvider('m-ready')
                .overrideWith((ref) => const <int, int>{}),
          ],
          child: MaterialApp(
            theme: _theme(),
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const Scaffold(
              body: TranscriptScrollableList(mediaId: 'm-ready', lines: lines),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(find.text('0:04'), findsOneWidget);
      expect(find.text('0:07'), findsNothing);
    },
  );

  testWidgets(
    'EchoLoopRecordingProgress does not crash when recording exceeds target',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: _theme(),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(
            body: Padding(
              padding: EdgeInsets.all(16),
              child: EchoLoopRecordingProgress(targetSec: 0.5),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(milliseconds: 200));

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'EchoLoopEdgeRow sizes phone drop button to 44x44 and caps blurred text',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [transcriptBlurModeProvider.overrideWith(_BlurOn.new)],
          child: MaterialApp(
            theme: _theme(),
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const Scaffold(
              body: EchoLoopEdgeRow(
                line: TranscriptLine(
                  text: 'This is a deliberately long sentence that would wrap across multiple lines if not capped to one line',
                  startMs: 1000,
                  durationMs: 3000,
                ),
                edge: EchoLoopEdge.above,
                canDrop: true,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final dropSize = tester.getSize(
        find.byKey(const ValueKey('echo-edge-drop-above')),
      );
      expect(dropSize.width, 44);
      expect(dropSize.height, 44);
      final addSize = tester.getSize(
        find.byKey(const ValueKey('echo-edge-add-above')),
      );
      expect(addSize.height, lessThanOrEqualTo(52));
    },
  );

  testWidgets('PlayerMoreMenuPanel scrolls cleanly on a 560px desktop window', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(880, 560);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          videoRowForMediaProvider('m-menu').overrideWith((ref) async => null),
          allTranscriptsForMediaProvider('m-menu')
              .overrideWith((ref) => Stream.value(const [])),
          transcriptDisplayReadinessForMediaProvider('m-menu')
              .overrideWithValue(TranscriptDisplayReadiness.empty),
          transcriptEnrichmentControllerProvider('m-menu')
              .overrideWithValue(const TranscriptEnrichmentState.idle()),
          loopClipExportAvailableProvider('m-menu')
              .overrideWith((ref) async => false),
        ],
        child: MaterialApp(
          theme: _theme(),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Align(
              alignment: Alignment.topRight,
              child: PlayerMoreMenuPanel(mediaId: 'm-menu', onChoose: (_) {}),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(SingleChildScrollView), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('TranscriptEmptyState does not create permanent 48px overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 700);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: _theme(),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: TranscriptEmptyState(
            onImport: () async {},
            showImportButton: false,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final scrollable = tester.state<ScrollableState>(
      find.byType(Scrollable).first,
    );
    expect(scrollable.position.maxScrollExtent, 0);
  });

  testWidgets('app_zh playbackRateTimes formats universal × suffix', (
    tester,
  ) async {
    final zh = await AppLocalizations.delegate.load(const Locale('zh'));
    expect(zh.playbackRateTimes('1.0'), '1.0×');
  });

  testWidgets(
    'TranscriptPanel omits Listen header bar and places line counter on active card',
    (tester) async {
      final echoCtrl = _EchoCtrl();
      const lines = [
        TranscriptLine(text: 'Hello', startMs: 0, durationMs: 2000),
        TranscriptLine(text: 'World', startMs: 2000, durationMs: 2000),
      ];
      final router = GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) =>
                const Scaffold(body: TranscriptPanel(mediaId: 'm-gate')),
          ),
        ],
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ...transcriptWordPracticeOffOverrides(),
            echoModeProvider.overrideWith(() => echoCtrl),
            transcriptBlurModeProvider.overrideWith(_BlurOff.new),
            activeCueIndexProvider('m-gate').overrideWithValue(0),
            displayPositionProvider.overrideWith(
              (ref) => Stream.value(const Duration(milliseconds: 500)),
            ),
            playerIsPlayingProvider.overrideWith((ref) => Stream.value(false)),
            transcriptLinesForMediaProvider('m-gate')
                .overrideWith((ref) => Stream.value(lines)),
            secondaryTranscriptLinesForMediaProvider('m-gate')
                .overrideWith((ref) => Stream.value(const <TranscriptLine>[])),
            transcriptFetchStatusProvider('m-gate').overrideWith(
              (ref) => const TranscriptFetchUiState(
                status: TranscriptFetchStatus.idle,
              ),
            ),
            videoRowForMediaProvider('m-gate')
                .overrideWith((ref) async => null),
            transcriptLineRecordingCountsProvider('m-gate')
                .overrideWith((ref) => const <int, int>{}),
          ],
          child: MaterialApp.router(
            theme: _theme(),
            routerConfig: router,
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('transcript-highlights-segmented')),
        findsNothing,
      );
      expect(find.text('1 / 2'), findsOneWidget);

      echoCtrl.activate(
        startLineIndex: 0,
        endLineIndex: 0,
        startTimeSeconds: 0,
        endTimeSeconds: 2,
      );
      await tester.pump();

      expect(
        find.byKey(const ValueKey('transcript-highlights-segmented')),
        findsNothing,
      );
    },
  );

  testWidgets('Dictate hint pill floats, dismisses on tap, and persists', (
    tester,
  ) async {
    final db = AppDatabase(executor: NativeDatabase.memory());
    addTearDown(db.close);
    const lines = [TranscriptLine(text: 'Hello', startMs: 0, durationMs: 2000)];
    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) =>
              const Scaffold(body: TranscriptPanel(mediaId: 'm-dictate')),
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...transcriptWordPracticeOffOverrides(),
          deviceGlobalAppDatabaseProvider.overrideWithValue(db),
          transcriptBlurModeProvider.overrideWith(_BlurOn.new),
          activeCueIndexProvider('m-dictate').overrideWithValue(0),
          displayPositionProvider.overrideWith(
            (ref) => Stream.value(const Duration(milliseconds: 500)),
          ),
          playerIsPlayingProvider.overrideWith((ref) => Stream.value(false)),
          transcriptLinesForMediaProvider('m-dictate')
              .overrideWith((ref) => Stream.value(lines)),
          secondaryTranscriptLinesForMediaProvider('m-dictate')
              .overrideWith((ref) => Stream.value(const <TranscriptLine>[])),
          transcriptFetchStatusProvider('m-dictate').overrideWith(
            (ref) => const TranscriptFetchUiState(
              status: TranscriptFetchStatus.idle,
            ),
          ),
          videoRowForMediaProvider('m-dictate')
              .overrideWith((ref) async => null),
          transcriptLineRecordingCountsProvider('m-dictate')
              .overrideWith((ref) => const <int, int>{}),
        ],
        child: MaterialApp.router(
          theme: _theme(),
          routerConfig: router,
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('dictate-hint-pill')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('dictate-hint-pill')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('dictate-hint-pill')), findsNothing);
    expect(
      await db.settingsDao.readSetting(
        SettingsKeys.transcriptDictateHintDismissed,
      ),
      isTrue,
    );
  });

  testWidgets('Dictate hint pill auto-dismisses on first cue peek', (
    tester,
  ) async {
    final db = AppDatabase(executor: NativeDatabase.memory());
    addTearDown(db.close);
    const lines = [TranscriptLine(text: 'Hello', startMs: 0, durationMs: 2000)];
    final container = ProviderContainer(
      overrides: [
        ...transcriptWordPracticeOffOverrides(),
        deviceGlobalAppDatabaseProvider.overrideWithValue(db),
        transcriptBlurModeProvider.overrideWith(_BlurOn.new),
        activeCueIndexProvider('m-peek').overrideWithValue(0),
        displayPositionProvider.overrideWith(
          (ref) => Stream.value(const Duration(milliseconds: 500)),
        ),
        playerIsPlayingProvider.overrideWith((ref) => Stream.value(false)),
        transcriptLinesForMediaProvider('m-peek')
            .overrideWith((ref) => Stream.value(lines)),
        secondaryTranscriptLinesForMediaProvider('m-peek')
            .overrideWith((ref) => Stream.value(const <TranscriptLine>[])),
        transcriptFetchStatusProvider('m-peek').overrideWith(
          (ref) =>
              const TranscriptFetchUiState(status: TranscriptFetchStatus.idle),
        ),
        videoRowForMediaProvider('m-peek').overrideWith((ref) async => null),
        transcriptLineRecordingCountsProvider('m-peek')
            .overrideWith((ref) => const <int, int>{}),
      ],
    );
    addTearDown(container.dispose);
    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) =>
              const Scaffold(body: TranscriptPanel(mediaId: 'm-peek')),
        ),
      ],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          theme: _theme(),
          routerConfig: router,
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('dictate-hint-pill')), findsOneWidget);
    container
        .read(tapRevealHoldCtrlProvider('m-peek').notifier)
        .setHold(cueId: 'cue-0', holdSeconds: 3);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('dictate-hint-pill')), findsNothing);
    expect(
      await db.settingsDao.readSetting(
        SettingsKeys.transcriptDictateHintDismissed,
      ),
      isTrue,
    );
  });

  testWidgets('TranscriptEditorLineCard uses tabular UI text for line label', (
    tester,
  ) async {
    final draft = TranscriptEditorCueDraft(
      line: const TranscriptLine(text: 'Hello', startMs: 0, durationMs: 1000),
      text: 'Hello',
      start: '0.00',
      duration: '1.00',
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: _theme(),
        locale: const Locale('zh'),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: TranscriptEditorLineCard(
            draft: draft,
            index: 0,
            saving: false,
            onChanged: () {},
          ),
        ),
      ),
    );
    await tester.pump();

    final zh = await AppLocalizations.delegate.load(const Locale('zh'));
    final label = tester.widget<Text>(
      find.text(zh.transcriptEditorLineLabel(0)),
    );
    expect(label.style?.fontFamily, isNot(kGeistMonoFamily));
    expect(
      label.style?.fontFeatures,
      contains(const FontFeature.tabularFigures()),
    );
  });

  testWidgets('TranscriptTileText zeroes letterSpacing in Arabic locale', (
    tester,
  ) async {
    const line = TranscriptLine(
      text: 'مرحبا بالعالم',
      startMs: 0,
      durationMs: 2000,
    );
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: _theme(),
          locale: const Locale('ar'),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(
            body: TranscriptTileText(
              line: line,
              mediaId: 'm-ar',
              primaryPlain: 'مرحبا بالعالم',
              secondaryText: null,
              lineFg: Colors.black,
              isActive: true,
              selectable: false,
              useAligned: false,
              isRevealed: true,
              loopActive: false,
              inLens: false,
              lensDistance: 0,
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    final text = tester.widget<Text>(find.text('مرحبا بالعالم'));
    expect(text.textSpan?.style?.letterSpacing, 0);
  });

  testWidgets('HighlightCard remix pill meets 36px touch height', (
    tester,
  ) async {
    const item = MediaHighlightItem(
      id: 'h-touch',
      cueIndex: 0,
      startMs: 4000,
      endMs: 6500,
      text: 'Let me sleep on it.',
      reusableChunk: 'sleep on it',
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: _theme(),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: HighlightCard(
            item: item,
            selected: false,
            onToggleSelected: () {},
            onJump: () {},
            onRemix: () {},
          ),
        ),
      ),
    );
    await tester.pump();

    final en = await AppLocalizations.delegate.load(const Locale('en'));
    final pill = find.ancestor(
      of: find.text(en.remixAction),
      matching: find.byType(Container),
    );
    expect(tester.getSize(pill.first).height, greaterThanOrEqualTo(36));
  });
}

class _EchoCtrl extends EchoMode {}

class _BlurOn extends TranscriptBlurMode {
  @override
  bool build() => true;
}

class _BlurOff extends TranscriptBlurMode {
  @override
  bool build() => false;
}
