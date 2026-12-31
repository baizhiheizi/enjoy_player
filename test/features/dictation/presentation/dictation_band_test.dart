import 'package:enjoy_player/core/theme/app_theme.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/domain/transcript_line.dart';
import 'package:enjoy_player/features/dictation/domain/dictation_models.dart';
import 'package:enjoy_player/features/dictation/presentation/dictation_band.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('DictationBand displays masked blocks when unchecked', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: DictationBand(
            lines: [
              TranscriptLine(startMs: 0, durationMs: 1000, text: 'Hello world'),
            ],
            fallbackReferenceText: '',
            regionStartMs: 0,
            regionDurationMs: 1000,
            currentPlaybackMs: 0,
            diffResult: null,
          ),
        ),
      ),
    );

    expect(find.byType(Container), findsWidgets);
    expect(find.text('Hello'), findsNothing);
    expect(find.text('world'), findsNothing);
  });

  testWidgets('long-press peeks the reference words, then re-masks', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: DictationBand(
            lines: [
              TranscriptLine(startMs: 0, durationMs: 1000, text: 'Hello world'),
            ],
            fallbackReferenceText: '',
            regionStartMs: 0,
            regionDurationMs: 1000,
            currentPlaybackMs: 0,
            diffResult: null,
          ),
        ),
      ),
    );

    expect(find.text('Hello'), findsNothing);

    await tester.longPress(find.byType(DictationBand));
    await tester.pump();
    expect(find.textContaining('Hello world'), findsOneWidget);

    await tester.pump(const Duration(seconds: 4));
    expect(find.textContaining('Hello world'), findsNothing);
  });

  testWidgets('tap does not peek the reference words', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: DictationBand(
            lines: [
              TranscriptLine(startMs: 0, durationMs: 1000, text: 'Hello world'),
            ],
            fallbackReferenceText: '',
            regionStartMs: 0,
            regionDurationMs: 1000,
            currentPlaybackMs: 0,
            diffResult: null,
          ),
        ),
      ),
    );

    await tester.tap(find.byType(DictationBand));
    await tester.pump();
    expect(find.textContaining('Hello world'), findsNothing);
  });

  testWidgets('DictationBand displays diff spans and legend when checked', (
    tester,
  ) async {
    const diff = DictationDiffResult(
      tokens: [
        DictationDiffToken(word: 'hello', op: DictationWordDiffOp.correct),
        DictationDiffToken(word: 'brave', op: DictationWordDiffOp.extra),
        DictationDiffToken(word: 'world', op: DictationWordDiffOp.missed),
      ],
      accuracy: 50,
      correctWords: 1,
      missedWords: 1,
      extraWords: 1,
    );

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: DictationBand(
            lines: [],
            fallbackReferenceText: 'hello world',
            regionStartMs: 0,
            regionDurationMs: 1000,
            currentPlaybackMs: 0,
            diffResult: diff,
          ),
        ),
      ),
    );

    expect(find.byType(RichText), findsWidgets);
    expect(find.text('brave'), findsOneWidget);
    expect(find.text('[world]'), findsOneWidget);
    expect(find.text('Correct'), findsOneWidget);
    expect(find.text('[Missed]'), findsOneWidget);
    expect(find.text('Extra'), findsOneWidget);
  });

  testWidgets('changing regionStartMs cancels active peek immediately', (
    tester,
  ) async {
    const lines = [
      TranscriptLine(startMs: 0, durationMs: 1000, text: 'Hello world'),
    ];
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: DictationBand(
            lines: lines,
            fallbackReferenceText: '',
            regionStartMs: 0,
            regionDurationMs: 1000,
            currentPlaybackMs: 0,
            diffResult: null,
          ),
        ),
      ),
    );

    await tester.longPress(find.byType(DictationBand));
    await tester.pump();
    expect(find.textContaining('Hello world'), findsOneWidget);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: DictationBand(
            lines: lines,
            fallbackReferenceText: '',
            regionStartMs: 1000,
            regionDurationMs: 1000,
            currentPlaybackMs: 1000,
            diffResult: null,
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.textContaining('Hello world'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('changing lines cancels active peek immediately', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: DictationBand(
            lines: [
              TranscriptLine(startMs: 0, durationMs: 1000, text: 'First line'),
            ],
            fallbackReferenceText: '',
            regionStartMs: 0,
            regionDurationMs: 1000,
            currentPlaybackMs: 0,
            diffResult: null,
          ),
        ),
      ),
    );

    await tester.longPress(find.byType(DictationBand));
    await tester.pump();
    expect(find.textContaining('First line'), findsOneWidget);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: DictationBand(
            lines: [
              TranscriptLine(startMs: 0, durationMs: 1000, text: 'Second line'),
            ],
            fallbackReferenceText: '',
            regionStartMs: 0,
            regionDurationMs: 1000,
            currentPlaybackMs: 0,
            diffResult: null,
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.textContaining('First line'), findsNothing);
    expect(find.textContaining('Second line'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('rebuilding with equal lines list preserves active peek', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DictationBand(
            lines: List.of(const [
              TranscriptLine(startMs: 0, durationMs: 1000, text: 'Hello world'),
            ]),
            fallbackReferenceText: '',
            regionStartMs: 0,
            regionDurationMs: 1000,
            currentPlaybackMs: 0,
            diffResult: null,
          ),
        ),
      ),
    );

    await tester.longPress(find.byType(DictationBand));
    await tester.pump();
    expect(find.textContaining('Hello world'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DictationBand(
            lines: List.of(const [
              TranscriptLine(startMs: 0, durationMs: 1000, text: 'Hello world'),
            ]),
            fallbackReferenceText: '',
            regionStartMs: 0,
            regionDurationMs: 1000,
            currentPlaybackMs: 250,
            diffResult: null,
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.textContaining('Hello world'), findsOneWidget);

    await tester.pump(const Duration(seconds: 4));
    expect(find.textContaining('Hello world'), findsNothing);
  });

  testWidgets('mouse hover peeks reference words and re-masks on exit', (
    tester,
  ) async {
    final theme = buildAppTheme(Brightness.light);
    final tokens = theme.extension<EnjoyThemeTokens>()!;
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: const Scaffold(
          body: DictationBand(
            lines: [
              TranscriptLine(startMs: 0, durationMs: 1000, text: 'Hello world'),
            ],
            fallbackReferenceText: '',
            regionStartMs: 0,
            regionDurationMs: 1000,
            currentPlaybackMs: 0,
            diffResult: null,
            textStyle: TextStyle(fontSize: 20),
          ),
        ),
      ),
    );

    final unplayedBox = tester.widget<Container>(find.byType(Container).last);
    final deco = unplayedBox.decoration! as ShapeDecoration;
    expect(deco.color, tokens.shape);
    expect(unplayedBox.constraints?.minHeight, closeTo(20 * 0.62, 0.01));

    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);

    await gesture.moveTo(tester.getCenter(find.byType(DictationBand)));
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('Hello world'), findsOneWidget);

    await gesture.moveTo(const Offset(500, 500));
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('Hello world'), findsNothing);
  });
}
