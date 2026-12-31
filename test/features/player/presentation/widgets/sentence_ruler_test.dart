import 'dart:async';

import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/domain/transcript_line.dart';
import 'package:enjoy_player/features/player/application/player_interactions.dart';
import 'package:enjoy_player/features/player/application/transport_slider_position_provider.dart';
import 'package:enjoy_player/features/player/presentation/widgets/transport/sentence_ruler.dart';
import 'package:enjoy_player/features/transcript/application/transcript_line_recording_counts_provider.dart';
import 'package:enjoy_player/features/transcript/application/transcript_lines_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _mediaId = 'm-ruler';
const _chrome = (
  mediaId: _mediaId,
  dexieTargetType: 'Audio',
  mediaType: 'audio',
  mediaTitle: 'Ruler test',
  thumbnailUrl: null,
  durationSeconds: 600.0,
  language: 'en',
);

Future<ProviderContainer> _pumpRuler(
  WidgetTester tester,
  Stream<Duration> positions,
) async {
  final container = ProviderContainer(
    overrides: [
      transportSliderPositionProvider.overrideWith((ref) => positions),
      transcriptLinesForMediaProvider(_mediaId).overrideWith(
        (ref) => Stream.value(const [
          TranscriptLine(text: 'one', startMs: 0, durationMs: 4000),
          TranscriptLine(text: 'two', startMs: 4000, durationMs: 4000),
        ]),
      ),
      transcriptLineRecordingCountsProvider(_mediaId)
          .overrideWith((ref) => const <int, int>{}),
    ],
  );
  addTearDown(container.dispose);
  final scheme = ColorScheme.fromSeed(seedColor: Colors.blue);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: ThemeData(
          colorScheme: scheme,
          extensions: [EnjoyThemeTokens.build(scheme)],
        ),
        home: const Scaffold(
          body: SizedBox(width: 400, child: SentenceRuler(chrome: _chrome)),
        ),
      ),
    ),
  );
  await tester.pump();
  return container;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('elapsed label follows position ticks without per-tick churn', (
    tester,
  ) async {
    final positions = StreamController<Duration>.broadcast();
    addTearDown(positions.close);
    await _pumpRuler(tester, positions.stream);

    positions.add(const Duration(seconds: 5));
    await tester.pump();
    await tester.pump();
    expect(find.text('0:05'), findsOneWidget);

    for (var i = 0; i < 100; i++) {
      positions.add(Duration(milliseconds: 5000 + i * 4));
    }
    await tester.pump();
    await tester.pump();
    expect(find.text('0:05'), findsOneWidget);
    expect(find.text('10:00'), findsOneWidget);

    positions.add(const Duration(seconds: 6));
    await tester.pump();
    await tester.pump();
    expect(find.text('0:06'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ruler paints a static track layer and a playhead layer', (
    tester,
  ) async {
    final positions = StreamController<Duration>.broadcast();
    addTearDown(positions.close);
    await _pumpRuler(tester, positions.stream);

    expect(find.byType(SentenceRuler), findsOneWidget);
    expect(tester.takeException(), isNull);

    positions.add(const Duration(seconds: 300));
    await tester.pump();
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('zero duration shows --:-- without lines and never 0:01', (
    tester,
  ) async {
    final positions = StreamController<Duration>.broadcast();
    addTearDown(positions.close);
    const zeroChrome = (
      mediaId: 'm-zero',
      dexieTargetType: 'Video',
      mediaType: 'video',
      mediaTitle: 'Zero duration',
      thumbnailUrl: null,
      durationSeconds: 0.0,
      language: 'en',
    );
    final container = ProviderContainer(
      overrides: [
        transportSliderPositionProvider.overrideWith((ref) => positions.stream),
        transcriptLinesForMediaProvider('m-zero')
            .overrideWith((ref) => Stream.value(const <TranscriptLine>[])),
        transcriptLineRecordingCountsProvider('m-zero')
            .overrideWith((ref) => const <int, int>{}),
      ],
    );
    addTearDown(container.dispose);
    final scheme = ColorScheme.fromSeed(seedColor: Colors.blue);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: ThemeData(
            colorScheme: scheme,
            extensions: [EnjoyThemeTokens.build(scheme)],
          ),
          home: const Scaffold(
            body: SizedBox(
              width: 400,
              child: SentenceRuler(chrome: zeroChrome),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('--:--'), findsOneWidget);
    expect(find.text('0:01'), findsNothing);
    final semantics = tester.widgetList<Semantics>(
      find.descendant(
        of: find.byType(SentenceRuler),
        matching: find.byType(Semantics),
      ),
    );
    expect(semantics.any((s) => s.properties.slider == true), isTrue);
  });

  testWidgets('zero duration falls back to last transcript line end', (
    tester,
  ) async {
    final positions = StreamController<Duration>.broadcast();
    addTearDown(positions.close);
    const zeroChrome = (
      mediaId: 'm-zero-lines',
      dexieTargetType: 'Video',
      mediaType: 'video',
      mediaTitle: 'Zero duration with lines',
      thumbnailUrl: null,
      durationSeconds: 0.0,
      language: 'en',
    );
    final container = ProviderContainer(
      overrides: [
        transportSliderPositionProvider.overrideWith((ref) => positions.stream),
        transcriptLinesForMediaProvider('m-zero-lines').overrideWith(
          (ref) => Stream.value(const [
            TranscriptLine(text: 'one', startMs: 0, durationMs: 4000),
            TranscriptLine(text: 'two', startMs: 4000, durationMs: 8000),
          ]),
        ),
        transcriptLineRecordingCountsProvider('m-zero-lines')
            .overrideWith((ref) => const <int, int>{}),
      ],
    );
    addTearDown(container.dispose);
    final scheme = ColorScheme.fromSeed(seedColor: Colors.blue);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: ThemeData(
            colorScheme: scheme,
            extensions: [EnjoyThemeTokens.build(scheme)],
          ),
          home: const Scaffold(
            body: SizedBox(
              width: 400,
              child: SentenceRuler(chrome: zeroChrome),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.text('0:12'), findsOneWidget);
    expect(find.text('0:01'), findsNothing);
  });

  testWidgets('layers paint in progress, tick, thumb order', (tester) async {
    final positions = StreamController<Duration>.broadcast();
    addTearDown(positions.close);
    await _pumpRuler(tester, positions.stream);

    positions.add(const Duration(seconds: 300));
    await tester.pump();
    await tester.pump();

    final painters = tester
        .widgetList<CustomPaint>(
          find.descendant(
            of: find.byType(SentenceRuler),
            matching: find.byType(CustomPaint),
          ),
        )
        .map((w) => w.painter.runtimeType.toString())
        .toList();

    expect(painters, [
      '_RulerProgressPainter',
      '_RulerTickPainter',
      '_RulerThumbPainter',
    ]);
    expect(tester.getSize(find.byType(SentenceRuler)).height, 22);
  });

  testWidgets('verticalHitPadding expands gesture height cleanly', (
    tester,
  ) async {
    final positions = StreamController<Duration>.broadcast();
    addTearDown(positions.close);
    final container = ProviderContainer(
      overrides: [
        transportSliderPositionProvider.overrideWith((ref) => positions.stream),
        transcriptLinesForMediaProvider(_mediaId).overrideWith(
          (ref) => Stream.value(const [
            TranscriptLine(text: 'one', startMs: 0, durationMs: 4000),
          ]),
        ),
        transcriptLineRecordingCountsProvider(_mediaId)
            .overrideWith((ref) => const <int, int>{}),
      ],
    );
    addTearDown(container.dispose);
    final scheme = ColorScheme.fromSeed(seedColor: Colors.blue);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: ThemeData(
            colorScheme: scheme,
            extensions: [EnjoyThemeTokens.build(scheme)],
          ),
          home: const Scaffold(
            body: SizedBox(
              width: 400,
              child: SentenceRuler(
                chrome: _chrome,
                verticalHitPadding: EdgeInsets.only(top: 6, bottom: 2),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(tester.getSize(find.byType(SentenceRuler)).height, 30);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'changing mediaId clears pending seek hold and cancels active drag',
    (tester) async {
      final positions = StreamController<Duration>.broadcast();
      addTearDown(positions.close);
      final seekFractions = <double>[];
      const nextMediaId = 'm-ruler-next';
      const nextChrome = (
        mediaId: nextMediaId,
        dexieTargetType: 'Audio',
        mediaType: 'audio',
        mediaTitle: 'Next test',
        thumbnailUrl: null,
        durationSeconds: 120.0,
        language: 'en',
      );
      final container = ProviderContainer(
        overrides: [
          transportSliderPositionProvider.overrideWith(
            (ref) => positions.stream,
          ),
          playerInteractionsProvider.overrideWith(
            (ref) => _RecordingPlayerInteractions(ref, seekFractions),
          ),
          transcriptLinesForMediaProvider(_mediaId).overrideWith(
            (ref) => Stream.value(const [
              TranscriptLine(text: 'one', startMs: 0, durationMs: 4000),
            ]),
          ),
          transcriptLinesForMediaProvider(nextMediaId).overrideWith(
            (ref) => Stream.value(const [
              TranscriptLine(text: 'next', startMs: 0, durationMs: 2000),
            ]),
          ),
          transcriptLineRecordingCountsProvider(_mediaId)
              .overrideWith((ref) => const <int, int>{}),
          transcriptLineRecordingCountsProvider(nextMediaId)
              .overrideWith((ref) => const <int, int>{}),
        ],
      );
      addTearDown(container.dispose);

      Widget wrap(
        ({
          String mediaId,
          String dexieTargetType,
          String mediaType,
          String mediaTitle,
          String? thumbnailUrl,
          double durationSeconds,
          String language,
        })
        chrome,
      ) {
        final scheme = ColorScheme.fromSeed(seedColor: Colors.blue);
        return UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: ThemeData(
              colorScheme: scheme,
              extensions: [EnjoyThemeTokens.build(scheme)],
            ),
            home: Scaffold(
              body: SizedBox(width: 400, child: SentenceRuler(chrome: chrome)),
            ),
          ),
        );
      }

      await tester.pumpWidget(wrap(_chrome));
      positions.add(const Duration(seconds: 10));
      await tester.pump();
      await tester.pump();
      expect(find.text('0:10'), findsOneWidget);

      final gestureFinder = find.descendant(
        of: find.byType(SentenceRuler),
        matching: find.byType(GestureDetector),
      );
      await tester.drag(gestureFinder, const Offset(150, 0));
      await tester.pump();
      expect(seekFractions, hasLength(1));
      expect(find.text('0:10'), findsNothing);

      await tester.pumpWidget(wrap(nextChrome));
      await tester.pump();
      expect(find.text('0:00'), findsOneWidget);
      expect(find.text('2:00'), findsOneWidget);

      final rect = tester.getRect(gestureFinder);
      final gesture = await tester.startGesture(
        rect.centerLeft + const Offset(20, 0),
      );
      await gesture.moveBy(const Offset(100, 0));
      await tester.pump();
      expect(find.text('0:00'), findsNothing);

      await tester.pumpWidget(wrap(_chrome));
      await tester.pump();
      await gesture.up();
      await tester.pump();

      expect(seekFractions, hasLength(1));
      expect(find.text('0:00'), findsOneWidget);
      expect(find.text('10:00'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}

class _RecordingPlayerInteractions extends PlayerInteractions {
  _RecordingPlayerInteractions(super.ref, this.seekFractions);

  final List<double> seekFractions;

  @override
  Future<void> seekToProgressFraction(double fraction) async {
    seekFractions.add(fraction);
  }
}
