import 'dart:convert';

import 'package:drift/native.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/data/api/api_client.dart';
import 'package:enjoy_player/data/api/services/ai/ai_api_providers.dart';
import 'package:enjoy_player/data/api/services/ai/media_highlights_api.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/domain/transcript_line.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/player/application/echo_mode_provider.dart';
import 'package:enjoy_player/features/player/application/player_controller.dart';
import 'package:enjoy_player/features/player/application/player_engine_test_double_provider.dart';
import 'package:enjoy_player/features/player/domain/playback_session.dart';
import 'package:enjoy_player/features/player/presentation/widgets/player_dock.dart';
import 'package:enjoy_player/features/player/presentation/widgets/player_dock_transport_buttons.dart';
import 'package:enjoy_player/features/transcript/application/media_highlights_controller.dart';
import 'package:enjoy_player/features/transcript/application/transcript_line_recording_counts_provider.dart';
import 'package:enjoy_player/features/transcript/application/transcript_lines_provider.dart';
import 'package:enjoy_player/features/transcript/application/transcript_playback_highlight_provider.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_echo_loop_edge_row.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_scrollable_list.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

import '../../../fakes/fakes.dart';

class _SignedInAuthCtrl extends AuthCtrl {
  @override
  Future<AuthState> build() async => const AuthSignedIn(
    profile: UserProfile(id: 'u1', email: 't@example.com', name: 'Test'),
  );
}

class _SessionPlayerController extends PlayerController {
  @override
  PlaybackSession? build() => PlaybackSession(
    mediaId: 'm1',
    dexieTargetType: 'Audio',
    mediaType: 'audio',
    mediaTitle: 'Highlights Test',
    durationSeconds: 18,
    currentTimeSeconds: 2.5,
    currentSegmentIndex: 1,
    language: 'en',
    startedAt: DateTime(2026),
    lastActiveAt: DateTime(2026),
  );
}

const _lines = [
  TranscriptLine(text: 'Intro line', startMs: 0, durationMs: 2000),
  TranscriptLine(text: 'First chunk line', startMs: 2000, durationMs: 2000),
  TranscriptLine(text: 'Second chunk line', startMs: 4000, durationMs: 2000),
  TranscriptLine(text: 'Middle filler', startMs: 6000, durationMs: 2000),
  TranscriptLine(text: 'Third single pick', startMs: 8000, durationMs: 2000),
  TranscriptLine(text: 'Trailing filler', startMs: 10000, durationMs: 2000),
];

MediaHighlightsApi _v2Api({
  List<Map<String, dynamic>> Function()? segmentsFactory,
}) => MediaHighlightsApi(
  ApiClient(
    httpClient: MockClient((_) async {
      final segments =
          segmentsFactory?.call() ??
          [
            {
              'id': 'hl-1-2',
              'start_cue_index': 1,
              'end_cue_index': 2,
              'start_ms': 2000,
              'end_ms': 6000,
              'reusable_chunk': 'attention capture',
              'note': 'Used for apps competing for focus.',
            },
            {
              'id': 'hl-4-4',
              'start_cue_index': 4,
              'end_cue_index': 4,
              'start_ms': 8000,
              'end_ms': 10000,
            },
          ];
      return http.Response(
        jsonEncode({
          'id': 'hl-v2-w',
          'cache_hit': true,
          'version': 'media_highlights:v2',
          'total_count': segments.length,
          'segments': segments,
        }),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    }),
    getBaseUrl: () async => 'https://api.example.com',
    getAccessToken: () async => 'tok',
  ),
);

ThemeData _theme() {
  final scheme = ColorScheme.fromSeed(seedColor: Colors.blue);
  return ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    extensions: [
      EnjoyThemeTokens.build(scheme),
      TranscriptTypographyTokens.build(
        useSerif: true,
        base: ThemeData.light().textTheme,
        scheme: scheme,
      ),
    ],
  );
}

Future<ProviderContainer> _pumpScene(
  WidgetTester tester, {
  required Size size,
  bool filterEnabled = false,
  bool echoActive = false,
  int activeGroupIndex = 0,
  int activeCueIndex = 1,
  MediaHighlightsApi? api,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  final db = AppDatabase(executor: NativeDatabase.memory());
  final engine = FakePlayerEngine();
  addTearDown(db.close);
  addTearDown(engine.dispose);

  final container = ProviderContainer(
    overrides: [
      appDatabaseProvider.overrideWithValue(db),
      deviceGlobalAppDatabaseProvider.overrideWithValue(db),
      authCtrlProvider.overrideWith(_SignedInAuthCtrl.new),
      mediaHighlightsApiProvider.overrideWithValue(api ?? _v2Api()),
      playerEngineTestDoubleProvider.overrideWithValue(engine),
      playerControllerProvider.overrideWith(_SessionPlayerController.new),
      transcriptHasLinesForMediaProvider('m1')
          .overrideWith((ref) => Stream.value(true)),
      transcriptLinesForMediaProvider('m1')
          .overrideWith((ref) => Stream.value(_lines)),
      secondaryTranscriptLinesForMediaProvider('m1')
          .overrideWith((ref) => Stream.value(const [])),
      transcriptLineRecordingCountsProvider('m1').overrideWithValue(const {}),
      transcriptPlaybackHighlightProvider('m1')
          .overrideWith((ref) => (cueIndex: activeCueIndex, wordIndex: null)),
    ],
  );
  addTearDown(container.dispose);

  final sub = container.listen(mediaHighlightsCtrlProvider('m1'), (_, _) {});
  addTearDown(sub.close);
  await container.read(authCtrlProvider.future);
  final ctrl = container.read(mediaHighlightsCtrlProvider('m1').notifier);
  await ctrl.load(primaryLines: _lines);
  if (filterEnabled) {
    ctrl.enableFilterAtCue(
      activeGroupIndex == 0 ? 1 : 4,
      lineCount: _lines.length,
    );
  }
  if (echoActive) {
    if (filterEnabled && activeGroupIndex == 0) {
      container
          .read(echoModeProvider.notifier)
          .activate(
            startLineIndex: 1,
            endLineIndex: 2,
            startTimeSeconds: 2,
            endTimeSeconds: 6,
          );
    } else {
      container.read(echoModeProvider.notifier).activateAtLine(_lines[1], 1);
    }
  }

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: Consumer(
        builder: (context, ref, _) {
          final chrome = playbackChromeOf(ref.watch(playerControllerProvider))!;
          return MaterialApp.router(
            theme: _theme(),
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            routerConfig: GoRouter(
              initialLocation: '/player/m1',
              routes: [
                GoRoute(
                  path: '/player/:id',
                  builder: (_, _) => Scaffold(
                    body: const TranscriptScrollableList(
                      mediaId: 'm1',
                      lines: _lines,
                    ),
                    bottomNavigationBar: PlayerDock(chrome: chrome),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}

void main() {
  testWidgets('filter OFF renders all lines with star markers on highlights', (
    tester,
  ) async {
    await _pumpScene(tester, size: const Size(360, 800), filterEnabled: false);

    expect(find.text('Intro line'), findsOneWidget);
    expect(find.text('Middle filler'), findsOneWidget);
    expect(find.text('Trailing filler'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('transcript-line-star')),
      findsNWidgets(3),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'filter ON renders only groups, connector hairline, and collapsible i note',
    (tester) async {
      final container = await _pumpScene(
        tester,
        size: const Size(360, 800),
        filterEnabled: true,
        activeGroupIndex: 0,
      );

      expect(find.text('Intro line'), findsNothing);
      expect(find.text('Middle filler'), findsNothing);
      expect(find.text('Trailing filler'), findsNothing);
      expect(find.text('First chunk line'), findsOneWidget);
      expect(find.text('Second chunk line'), findsOneWidget);
      expect(find.text('Third single pick'), findsOneWidget);
      expect(find.text('1 / 2'), findsOneWidget);

      expect(find.byKey(const ValueKey('highlight-info-strip')), findsNothing);
      expect(find.text('attention capture'), findsNothing);
      expect(find.text('intermediate'), findsNothing);

      await tester.tap(find.byKey(const ValueKey('highlight-info-toggle')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('highlight-info-strip')),
        findsOneWidget,
      );
      expect(find.text('attention capture'), findsOneWidget);
      expect(find.text('Used for apps competing for focus.'), findsOneWidget);

      container.read(mediaHighlightsCtrlProvider('m1').notifier).selectGroup(1);
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('highlight-info-strip')), findsNothing);
      expect(
        find.byKey(const ValueKey('highlight-group-connector-0')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Echo with filter ON hides edge rows and shows k/M + info toggle',
    (tester) async {
      await _pumpScene(
        tester,
        size: const Size(360, 800),
        filterEnabled: true,
        echoActive: true,
        activeGroupIndex: 0,
      );

      expect(find.byType(EchoLoopEdgeRow), findsNothing);
      expect(find.text('1 / 2'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('highlight-info-toggle')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('PlayerDock disables boundary skip buttons and steps groups', (
    tester,
  ) async {
    final container = await _pumpScene(
      tester,
      size: const Size(360, 800),
      filterEnabled: true,
      activeGroupIndex: 0,
    );
    final l10n = AppLocalizations.of(tester.element(find.byType(PlayerDock)))!;
    DockIconButton buttonFor(String tooltip) => tester
        .widgetList<DockIconButton>(find.byType(DockIconButton))
        .firstWhere((b) => b.tooltip == tooltip);

    expect(buttonFor(l10n.previousLine).enabled, isFalse);
    expect(buttonFor(l10n.nextLine).enabled, isTrue);

    await tester.tap(find.byTooltip(l10n.nextLine));
    await tester.pumpAndSettle();

    expect(
      container.read(mediaHighlightsCtrlProvider('m1')).activeGroupIndex,
      1,
    );
    expect(buttonFor(l10n.previousLine).enabled, isTrue);
    expect(buttonFor(l10n.nextLine).enabled, isFalse);
    expect(tester.takeException(), isNull);
  });

  for (final width in const [320.0, 360.0]) {
    testWidgets(
      'filtered Echo + expanded note has zero overflow at ${width.toInt()}px',
      (tester) async {
        final container = await _pumpScene(
          tester,
          size: Size(width, 800),
          filterEnabled: true,
          echoActive: true,
          activeGroupIndex: 0,
        );
        container
            .read(mediaHighlightsCtrlProvider('m1').notifier)
            .toggleNoteExpanded();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'replacing highlight segments in place updates filtered virtual items',
    (tester) async {
      var call = 0;
      final api = _v2Api(
        segmentsFactory: () {
          call++;
          if (call == 1) {
            return [
              {
                'id': 'hl-1-2',
                'start_cue_index': 1,
                'end_cue_index': 2,
                'start_ms': 2000,
                'end_ms': 6000,
              },
            ];
          }
          return [
            {
              'id': 'hl-3-3',
              'start_cue_index': 3,
              'end_cue_index': 3,
              'start_ms': 6000,
              'end_ms': 8000,
            },
          ];
        },
      );
      final container = await _pumpScene(
        tester,
        size: const Size(360, 800),
        filterEnabled: true,
        activeGroupIndex: 0,
        api: api,
      );

      expect(find.text('First chunk line'), findsOneWidget);
      expect(find.text('Middle filler'), findsNothing);

      await container
          .read(mediaHighlightsCtrlProvider('m1').notifier)
          .load(primaryLines: _lines);
      await tester.pumpAndSettle();

      expect(find.text('First chunk line'), findsNothing);
      expect(find.text('Middle filler'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
