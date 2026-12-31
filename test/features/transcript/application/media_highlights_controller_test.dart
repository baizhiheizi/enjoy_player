import 'dart:async';
import 'dart:convert';

import 'package:drift/native.dart';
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
import 'package:enjoy_player/features/player/application/highlight_gap_skipper.dart';
import 'package:enjoy_player/features/player/application/player_controller.dart';
import 'package:enjoy_player/features/player/application/player_engine_test_double_provider.dart';
import 'package:enjoy_player/features/player/application/player_interactions.dart';
import 'package:enjoy_player/features/player/domain/playback_session.dart';
import 'package:enjoy_player/features/transcript/application/media_highlights_controller.dart';
import 'package:enjoy_player/features/transcript/application/transcript_lines_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../../../fakes/fakes.dart';

class _SignedInAuthCtrl extends AuthCtrl {
  @override
  Future<AuthState> build() async => const AuthSignedIn(
    profile: UserProfile(id: 'u1', email: 't@example.com', name: 'Test'),
  );
}

class _SignedOutAuthCtrl extends AuthCtrl {
  @override
  Future<AuthState> build() async => const AuthSignedOut();
}

class _SessionPlayerController extends PlayerController {
  _SessionPlayerController(this.initial);

  final PlaybackSession initial;

  @override
  PlaybackSession? build() => initial;
}

const _lines = [
  TranscriptLine(text: 'Line 0', startMs: 0, durationMs: 2000),
  TranscriptLine(text: 'Line 1', startMs: 2000, durationMs: 2000),
  TranscriptLine(text: 'Line 2', startMs: 4000, durationMs: 2000),
  TranscriptLine(text: 'Line 3', startMs: 6000, durationMs: 2000),
  TranscriptLine(text: 'Line 4', startMs: 8000, durationMs: 2000),
  TranscriptLine(text: 'Line 5', startMs: 10000, durationMs: 2000),
  TranscriptLine(text: 'Line 6', startMs: 12000, durationMs: 2000),
];

ApiClient _mockApiClient(MockClient client) => ApiClient(
  httpClient: client,
  getBaseUrl: () async => 'https://api.example.com',
  getAccessToken: () async => 'tok',
);

MediaHighlightsApi _sampleApi(int Function() onCall) => MediaHighlightsApi(
  _mockApiClient(
    MockClient((_) async {
      onCall();
      return http.Response(
        jsonEncode({
          'id': 'hl-v2-1',
          'cache_hit': false,
          'version': 'media_highlights:v2',
          'total_count': 2,
          'segments': [
            {
              'id': 'hl-1-2',
              'start_cue_index': 1,
              'end_cue_index': 2,
              'start_ms': 2000,
              'end_ms': 6000,
              'reusable_chunk': 'take a stand',
              'note': 'Express a firm opinion.',
            },
            {
              'id': 'hl-5-5',
              'start_cue_index': 5,
              'end_cue_index': 5,
              'start_ms': 10000,
              'end_ms': 12000,
            },
          ],
        }),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    }),
  ),
);

PlaybackSession _session({double currentTimeSeconds = 0}) => PlaybackSession(
  mediaId: 'm1',
  dexieTargetType: 'Audio',
  mediaType: 'audio',
  mediaTitle: 'Sample',
  durationSeconds: 14,
  currentTimeSeconds: currentTimeSeconds,
  currentSegmentIndex: 0,
  language: 'en',
  startedAt: DateTime(2026),
  lastActiveAt: DateTime(2026),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('snapHighlightSegmentIndex snaps in, upcoming, and last', () {
    const segments = [
      MediaHighlightSegment(
        id: 'hl-1-2',
        startCueIndex: 1,
        endCueIndex: 2,
        startMs: 2000,
        endMs: 6000,
      ),
      MediaHighlightSegment(
        id: 'hl-5-5',
        startCueIndex: 5,
        endCueIndex: 5,
        startMs: 10000,
        endMs: 12000,
      ),
    ];

    expect(snapHighlightSegmentIndex(segments: segments, cueIndex: 0), 0);
    expect(snapHighlightSegmentIndex(segments: segments, cueIndex: 2), 0);
    expect(snapHighlightSegmentIndex(segments: segments, cueIndex: 3), 1);
    expect(snapHighlightSegmentIndex(segments: segments, cueIndex: 6), 1);
    expect(snapHighlightSegmentIndex(segments: const [], cueIndex: 0), -1);
  });

  test('signed-out load marks requiresSignIn without calling API', () async {
    final db = AppDatabase(executor: NativeDatabase.memory());
    addTearDown(db.close);
    var calls = 0;
    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        deviceGlobalAppDatabaseProvider.overrideWithValue(db),
        authCtrlProvider.overrideWith(_SignedOutAuthCtrl.new),
        mediaHighlightsApiProvider.overrideWithValue(_sampleApi(() => ++calls)),
        transcriptLinesForMediaProvider('m1')
            .overrideWith((ref) => Stream.value(_lines)),
      ],
    );
    addTearDown(container.dispose);

    await container.read(authCtrlProvider.future);
    final outcome = await container
        .read(mediaHighlightsCtrlProvider('m1').notifier)
        .load(primaryLines: _lines);

    expect(outcome, HighlightToggleOutcome.signInRequired);
    expect(calls, 0);
    expect(
      container.read(mediaHighlightsCtrlProvider('m1')).requiresSignIn,
      isTrue,
    );
  });

  test('noteExpanded resets collapsed when switching groups', () async {
    final db = AppDatabase(executor: NativeDatabase.memory());
    addTearDown(db.close);
    var calls = 0;
    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        deviceGlobalAppDatabaseProvider.overrideWithValue(db),
        authCtrlProvider.overrideWith(_SignedInAuthCtrl.new),
        mediaHighlightsApiProvider.overrideWithValue(_sampleApi(() => ++calls)),
        transcriptLinesForMediaProvider('m1')
            .overrideWith((ref) => Stream.value(_lines)),
      ],
    );
    addTearDown(container.dispose);
    final sub = container.listen(mediaHighlightsCtrlProvider('m1'), (_, _) {});
    addTearDown(sub.close);

    await container.read(authCtrlProvider.future);
    final ctrl = container.read(mediaHighlightsCtrlProvider('m1').notifier);
    await ctrl.load(primaryLines: _lines);
    ctrl.enableFilterAtCue(1, lineCount: _lines.length);
    ctrl.toggleNoteExpanded();
    expect(
      container.read(mediaHighlightsCtrlProvider('m1')).noteExpanded,
      isTrue,
    );

    ctrl.selectGroup(1);
    expect(
      container.read(mediaHighlightsCtrlProvider('m1')).activeGroupIndex,
      1,
    );
    expect(
      container.read(mediaHighlightsCtrlProvider('m1')).noteExpanded,
      isFalse,
    );
  });

  test(
    'toggleHighlightFilter snaps in/out, locks Echo group, and guards resize',
    () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      var calls = 0;
      final engine = FakePlayerEngine();
      addTearDown(engine.dispose);
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          deviceGlobalAppDatabaseProvider.overrideWithValue(db),
          authCtrlProvider.overrideWith(_SignedInAuthCtrl.new),
          mediaHighlightsApiProvider.overrideWithValue(
            _sampleApi(() => ++calls),
          ),
          playerEngineTestDoubleProvider.overrideWithValue(engine),
          playerControllerProvider.overrideWith(
            () => _SessionPlayerController(_session(currentTimeSeconds: 0.5)),
          ),
          transcriptLinesForMediaProvider('m1')
              .overrideWith((ref) => Stream.value(_lines)),
        ],
      );
      addTearDown(container.dispose);
      final sub = container.listen(
        mediaHighlightsCtrlProvider('m1'),
        (_, _) {},
      );
      final linesSub = container.listen(
        transcriptLinesForMediaProvider('m1'),
        (_, _) {},
      );
      addTearDown(sub.close);
      addTearDown(linesSub.close);
      await container.read(authCtrlProvider.future);
      await container.read(transcriptLinesForMediaProvider('m1').future);

      container.read(echoModeProvider.notifier).activateAtLine(_lines[1], 1);
      final interactions = container.read(playerInteractionsProvider);

      final onOutcome = await interactions.toggleHighlightFilter(
        primaryLines: _lines,
      );
      expect(onOutcome, HighlightToggleOutcome.enabled);
      expect(calls, 1);

      final echoLocked = container.read(echoModeProvider);
      expect(echoLocked.active, isTrue);
      expect(echoLocked.startLineIndex, 1);
      expect(echoLocked.endLineIndex, 2);

      await interactions.expandEchoForward();
      await interactions.expandEchoBackward();
      await interactions.shrinkEchoForward();
      await interactions.shrinkEchoBackward();
      expect(container.read(echoModeProvider), echoLocked);

      await interactions.nextLine();
      expect(
        container.read(mediaHighlightsCtrlProvider('m1')).activeGroupIndex,
        1,
      );
      expect(container.read(echoModeProvider).startLineIndex, 5);
      expect(container.read(echoModeProvider).endLineIndex, 5);
      expect(engine.seekCalls.last, const Duration(milliseconds: 10000));

      final offOutcome = await interactions.toggleHighlightFilter(
        primaryLines: _lines,
      );
      expect(offOutcome, HighlightToggleOutcome.disabled);
      expect(container.read(echoModeProvider).startLineIndex, 5);
      expect(container.read(echoModeProvider).endLineIndex, 5);

      await interactions.expandEchoForward();
      expect(container.read(echoModeProvider).endLineIndex, 6);
    },
  );

  test(
    'HighlightGapSkipper skips to next segment and pauses after last segment',
    () {
      const segments = [
        MediaHighlightSegment(
          id: 'hl-1-2',
          startCueIndex: 1,
          endCueIndex: 2,
          startMs: 2000,
          endMs: 6000,
        ),
        MediaHighlightSegment(
          id: 'hl-5-5',
          startCueIndex: 5,
          endCueIndex: 5,
          startMs: 10000,
          endMs: 12000,
        ),
      ];

      expect(
        decideHighlightPlayback(
          segments: segments,
          activeGroupIndex: 0,
          positionSeconds: 5.9,
          prevPositionSeconds: 5.8,
          isPlaying: true,
          pausedAtLastEnd: false,
        ),
        isA<HighlightOk>(),
      );

      final skip = decideHighlightPlayback(
        segments: segments,
        activeGroupIndex: 0,
        positionSeconds: 6.05,
        prevPositionSeconds: 5.9,
        isPlaying: true,
        pausedAtLastEnd: false,
      );
      expect(skip, isA<HighlightSkipToSegment>());
      final skipDecision = skip as HighlightSkipToSegment;
      expect(skipDecision.nextGroupIndex, 1);
      expect(skipDecision.startSeconds, 10.0);

      expect(
        decideHighlightPlayback(
          segments: segments,
          activeGroupIndex: 1,
          positionSeconds: 12.1,
          prevPositionSeconds: 11.9,
          isPlaying: true,
          pausedAtLastEnd: false,
        ),
        isA<HighlightPauseAtEnd>(),
      );

      expect(
        decideHighlightPlayback(
          segments: segments,
          activeGroupIndex: 1,
          positionSeconds: 12.5,
          prevPositionSeconds: 12.1,
          isPlaying: true,
          pausedAtLastEnd: false,
        ),
        isA<HighlightOk>(),
      );

      expect(
        decideHighlightPlayback(
          segments: segments,
          activeGroupIndex: 0,
          positionSeconds: 6.05,
          prevPositionSeconds: 5.9,
          isPlaying: false,
          pausedAtLastEnd: false,
        ),
        isA<HighlightOk>(),
      );
    },
  );

  test(
    'HighlightGapSkipper respects manual seeks and skips while playing',
    () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final engine = FakePlayerEngine();
      addTearDown(engine.dispose);
      var calls = 0;
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          deviceGlobalAppDatabaseProvider.overrideWithValue(db),
          authCtrlProvider.overrideWith(_SignedInAuthCtrl.new),
          mediaHighlightsApiProvider.overrideWithValue(
            _sampleApi(() => ++calls),
          ),
          playerEngineTestDoubleProvider.overrideWithValue(engine),
          playerControllerProvider.overrideWith(
            () => _SessionPlayerController(_session(currentTimeSeconds: 2.0)),
          ),
          transcriptLinesForMediaProvider('m1')
              .overrideWith((ref) => Stream.value(_lines)),
        ],
      );
      addTearDown(container.dispose);
      final sub = container.listen(
        mediaHighlightsCtrlProvider('m1'),
        (_, _) {},
      );
      addTearDown(sub.close);
      await container.read(authCtrlProvider.future);
      final ctrl = container.read(mediaHighlightsCtrlProvider('m1').notifier);
      await ctrl.load(primaryLines: _lines);
      ctrl.enableFilterAtCue(1, lineCount: _lines.length);

      final skipperProvider = Provider<HighlightGapSkipper>(
        (ref) => HighlightGapSkipper(
          ref: ref,
          getEngine: () => engine,
          getSession: () => ref.read(playerControllerProvider),
        ),
      );
      final skipper = container.read(skipperProvider);

      expect(skipper.needsEnforcement(5.8, isPlaying: true), isFalse);
      expect(skipper.needsEnforcement(6.05, isPlaying: true), isTrue);
      await skipper.enforceTick(6.05, isPlaying: true);

      expect(
        container.read(mediaHighlightsCtrlProvider('m1')).activeGroupIndex,
        1,
      );
      expect(engine.seekCalls.last, const Duration(milliseconds: 10000));

      skipper.onManualSeek(13.0);
      expect(skipper.needsEnforcement(13.2, isPlaying: true), isFalse);
      expect(engine.pauseCallCount, 0);

      skipper.onManualSeek(10.5);
      expect(skipper.needsEnforcement(11.8, isPlaying: true), isFalse);
      expect(skipper.needsEnforcement(12.1, isPlaying: true), isTrue);
      await skipper.enforceTick(12.1, isPlaying: true);
      expect(engine.pauseCallCount, 1);
    },
  );

  test(
    'cross-group seek while Echo is locked clamps audio and keeps group',
    () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final engine = FakePlayerEngine();
      addTearDown(engine.dispose);
      var calls = 0;
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          deviceGlobalAppDatabaseProvider.overrideWithValue(db),
          authCtrlProvider.overrideWith(_SignedInAuthCtrl.new),
          mediaHighlightsApiProvider.overrideWithValue(
            _sampleApi(() => ++calls),
          ),
          playerEngineTestDoubleProvider.overrideWithValue(engine),
          playerControllerProvider.overrideWith(
            () => _SessionPlayerController(_session(currentTimeSeconds: 3.0)),
          ),
          transcriptLinesForMediaProvider('m1')
              .overrideWith((ref) => Stream.value(_lines)),
        ],
      );
      addTearDown(container.dispose);
      final sub = container.listen(
        mediaHighlightsCtrlProvider('m1'),
        (_, _) {},
      );
      final linesSub = container.listen(
        transcriptLinesForMediaProvider('m1'),
        (_, _) {},
      );
      addTearDown(sub.close);
      addTearDown(linesSub.close);
      await container.read(authCtrlProvider.future);
      await container.read(transcriptLinesForMediaProvider('m1').future);

      container
          .read(echoModeProvider.notifier)
          .activate(
            startLineIndex: 1,
            endLineIndex: 2,
            startTimeSeconds: 2,
            endTimeSeconds: 6,
          );
      final ctrl = container.read(mediaHighlightsCtrlProvider('m1').notifier);
      await ctrl.load(primaryLines: _lines);
      ctrl.enableFilterAtCue(1, lineCount: _lines.length);

      await container
          .read(playerControllerProvider.notifier)
          .seekTo(const Duration(seconds: 11));

      expect(
        container.read(mediaHighlightsCtrlProvider('m1')).activeGroupIndex,
        0,
      );
      expect(container.read(echoModeProvider).startLineIndex, 1);
      expect(container.read(echoModeProvider).endLineIndex, 2);
      expect(engine.seekCalls.last.inMilliseconds, lessThanOrEqualTo(6000));
      expect(engine.seekCalls.last.inMilliseconds, greaterThanOrEqualTo(2000));
    },
  );

  test(
    'enabling Listen highlights in gap right after group A snaps to group B',
    () async {
      const gapLines = [
        TranscriptLine(text: 'Line 0', startMs: 0, durationMs: 2000),
        TranscriptLine(text: 'Line 1', startMs: 2000, durationMs: 2000),
        TranscriptLine(text: 'Line 2', startMs: 4000, durationMs: 2000),
        TranscriptLine(text: 'Line 3', startMs: 8000, durationMs: 2000),
        TranscriptLine(text: 'Line 4', startMs: 10000, durationMs: 2000),
        TranscriptLine(text: 'Line 5', startMs: 12000, durationMs: 2000),
        TranscriptLine(text: 'Line 6', startMs: 14000, durationMs: 2000),
      ];
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final engine = FakePlayerEngine();
      addTearDown(engine.dispose);
      final api = MediaHighlightsApi(
        _mockApiClient(
          MockClient(
            (_) async => http.Response(
              jsonEncode({
                'id': 'hl-gap',
                'cache_hit': false,
                'version': 'media_highlights:v2',
                'total_count': 2,
                'segments': [
                  {
                    'id': 'hl-1-2',
                    'start_cue_index': 1,
                    'end_cue_index': 2,
                    'start_ms': 2000,
                    'end_ms': 6000,
                  },
                  {
                    'id': 'hl-5-5',
                    'start_cue_index': 5,
                    'end_cue_index': 5,
                    'start_ms': 12000,
                    'end_ms': 14000,
                  },
                ],
              }),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            ),
          ),
        ),
      );
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          deviceGlobalAppDatabaseProvider.overrideWithValue(db),
          authCtrlProvider.overrideWith(_SignedInAuthCtrl.new),
          mediaHighlightsApiProvider.overrideWithValue(api),
          playerEngineTestDoubleProvider.overrideWithValue(engine),
          playerControllerProvider.overrideWith(
            () => _SessionPlayerController(_session(currentTimeSeconds: 7.0)),
          ),
          transcriptLinesForMediaProvider('m1')
              .overrideWith((ref) => Stream.value(gapLines)),
        ],
      );
      addTearDown(container.dispose);
      final sub = container.listen(
        mediaHighlightsCtrlProvider('m1'),
        (_, _) {},
      );
      final linesSub = container.listen(
        transcriptLinesForMediaProvider('m1'),
        (_, _) {},
      );
      addTearDown(sub.close);
      addTearDown(linesSub.close);
      await container.read(authCtrlProvider.future);
      await container.read(transcriptLinesForMediaProvider('m1').future);

      final outcome = await container
          .read(playerInteractionsProvider)
          .toggleHighlightFilter(primaryLines: gapLines);

      expect(outcome, HighlightToggleOutcome.enabled);
      expect(
        container.read(mediaHighlightsCtrlProvider('m1')).activeGroupIndex,
        1,
      );
      expect(engine.seekCalls.last, const Duration(milliseconds: 12000));
    },
  );

  test(
    'same-length track replacement invalidates cached and in-flight responses',
    () async {
      const replacementLines = [
        TranscriptLine(text: 'New 0', startMs: 0, durationMs: 1500),
        TranscriptLine(text: 'New 1', startMs: 1500, durationMs: 1500),
        TranscriptLine(text: 'New 2', startMs: 3000, durationMs: 1500),
        TranscriptLine(text: 'New 3', startMs: 4500, durationMs: 1500),
        TranscriptLine(text: 'New 4', startMs: 6000, durationMs: 1500),
        TranscriptLine(text: 'New 5', startMs: 7500, durationMs: 1500),
        TranscriptLine(text: 'New 6', startMs: 9000, durationMs: 1500),
      ];
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final engine = FakePlayerEngine();
      addTearDown(engine.dispose);
      var calls = 0;
      final firstResponse = Completer<http.Response>();
      final api = MediaHighlightsApi(
        _mockApiClient(
          MockClient((_) async {
            calls++;
            if (calls == 2) return firstResponse.future;
            final segmentId = calls == 1 ? 'hl-1-2' : 'hl-3-3';
            final startCue = calls == 1 ? 1 : 3;
            final endCue = calls == 1 ? 2 : 3;
            final startMs = calls == 1 ? 2000 : 4500;
            final endMs = calls == 1 ? 6000 : 6000;
            return http.Response(
              jsonEncode({
                'id': 'hl-call-$calls',
                'cache_hit': false,
                'version': 'media_highlights:v2',
                'total_count': 1,
                'segments': [
                  {
                    'id': segmentId,
                    'start_cue_index': startCue,
                    'end_cue_index': endCue,
                    'start_ms': startMs,
                    'end_ms': endMs,
                  },
                ],
              }),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }),
        ),
      );
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          deviceGlobalAppDatabaseProvider.overrideWithValue(db),
          authCtrlProvider.overrideWith(_SignedInAuthCtrl.new),
          mediaHighlightsApiProvider.overrideWithValue(api),
          playerEngineTestDoubleProvider.overrideWithValue(engine),
          playerControllerProvider.overrideWith(
            () => _SessionPlayerController(_session(currentTimeSeconds: 2.5)),
          ),
          transcriptLinesForMediaProvider('m1')
              .overrideWith((ref) => Stream.value(_lines)),
        ],
      );
      addTearDown(container.dispose);
      final sub = container.listen(
        mediaHighlightsCtrlProvider('m1'),
        (_, _) {},
      );
      addTearDown(sub.close);
      await container.read(authCtrlProvider.future);

      final ctrl = container.read(mediaHighlightsCtrlProvider('m1').notifier);
      await ctrl.load(primaryLines: _lines);
      expect(
        container.read(mediaHighlightsCtrlProvider('m1')).segments.single.id,
        'hl-1-2',
      );
      expect(
        container.read(mediaHighlightsCtrlProvider('m1')).linesFingerprint,
        highlightLinesFingerprint(_lines),
      );

      expect(ctrl.invalidateIfLinesChanged(replacementLines), isTrue);
      expect(
        container.read(mediaHighlightsCtrlProvider('m1')).segments,
        isEmpty,
      );

      final staleLoad = ctrl.load(primaryLines: _lines);
      await Future<void>.delayed(Duration.zero);
      final freshLoad = ctrl.load(primaryLines: replacementLines);
      firstResponse.complete(
        http.Response(
          jsonEncode({
            'id': 'hl-stale',
            'cache_hit': false,
            'version': 'media_highlights:v2',
            'total_count': 1,
            'segments': [
              {
                'id': 'hl-stale-seg',
                'start_cue_index': 0,
                'end_cue_index': 0,
                'start_ms': 0,
                'end_ms': 1000,
              },
            ],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        ),
      );

      final staleOutcome = await staleLoad;
      final freshOutcome = await freshLoad;
      expect(staleOutcome, HighlightToggleOutcome.loading);
      expect(freshOutcome, HighlightToggleOutcome.enabled);
      expect(
        container.read(mediaHighlightsCtrlProvider('m1')).segments.single.id,
        'hl-3-3',
      );
      expect(
        container.read(mediaHighlightsCtrlProvider('m1')).linesFingerprint,
        highlightLinesFingerprint(replacementLines),
      );
      expect(calls, 3);
    },
  );

  test(
    'track stream A -> empty -> B clears highlights and drops late A response',
    () async {
      const linesB = [
        TranscriptLine(text: 'Track B 0', startMs: 0, durationMs: 1000),
        TranscriptLine(text: 'Track B 1', startMs: 1000, durationMs: 1000),
      ];
      final linesStream = StreamController<List<TranscriptLine>>.broadcast();
      addTearDown(linesStream.close);
      final lateA = Completer<http.Response>();
      var calls = 0;
      final api = MediaHighlightsApi(
        _mockApiClient(
          MockClient((_) async {
            calls++;
            if (calls == 2) return lateA.future;
            return http.Response(
              jsonEncode({
                'id': 'hl-a-$calls',
                'cache_hit': false,
                'version': 'media_highlights:v2',
                'total_count': 1,
                'segments': [
                  {
                    'id': 'hl-1-2',
                    'start_cue_index': 1,
                    'end_cue_index': 2,
                    'start_ms': 2000,
                    'end_ms': 6000,
                  },
                ],
              }),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }),
        ),
      );
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          deviceGlobalAppDatabaseProvider.overrideWithValue(db),
          authCtrlProvider.overrideWith(_SignedInAuthCtrl.new),
          mediaHighlightsApiProvider.overrideWithValue(api),
          transcriptLinesForMediaProvider('m1')
              .overrideWith((ref) => linesStream.stream),
        ],
      );
      addTearDown(container.dispose);
      final sub = container.listen(
        mediaHighlightsCtrlProvider('m1'),
        (_, _) {},
      );
      addTearDown(sub.close);
      await container.read(authCtrlProvider.future);

      linesStream.add(_lines);
      await Future<void>.delayed(Duration.zero);

      final ctrl = container.read(mediaHighlightsCtrlProvider('m1').notifier);
      await ctrl.load(primaryLines: _lines);
      ctrl.enableFilterAtCue(1, lineCount: _lines.length);
      expect(
        container.read(mediaHighlightsCtrlProvider('m1')).isFilterActive,
        isTrue,
      );

      linesStream.add(const []);
      await Future<void>.delayed(Duration.zero);
      var state = container.read(mediaHighlightsCtrlProvider('m1'));
      expect(state.filterEnabled, isFalse);
      expect(state.segments, isEmpty);
      expect(state.linesFingerprint, isNull);

      linesStream.add(linesB);
      await Future<void>.delayed(Duration.zero);

      final staleLoad = ctrl.load(primaryLines: _lines);
      await Future<void>.delayed(Duration.zero);
      linesStream.add(const []);
      await Future<void>.delayed(Duration.zero);
      linesStream.add(linesB);
      await Future<void>.delayed(Duration.zero);

      lateA.complete(
        http.Response(
          jsonEncode({
            'id': 'hl-late-a',
            'cache_hit': false,
            'version': 'media_highlights:v2',
            'total_count': 1,
            'segments': [
              {
                'id': 'hl-stale',
                'start_cue_index': 0,
                'end_cue_index': 0,
                'start_ms': 0,
                'end_ms': 1000,
              },
            ],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        ),
      );
      final outcome = await staleLoad;
      expect(outcome, HighlightToggleOutcome.loading);
      state = container.read(mediaHighlightsCtrlProvider('m1'));
      expect(state.segments, isEmpty);
      expect(state.filterEnabled, isFalse);
      expect(state.isLoading, isFalse);
      expect(state.linesFingerprint, isNull);
    },
  );
}
