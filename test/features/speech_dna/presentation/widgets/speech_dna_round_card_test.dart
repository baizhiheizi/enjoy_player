import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_selection_controls.dart';
import 'package:enjoy_player/features/speech_dna/domain/speech_dna_models.dart';
import 'package:enjoy_player/features/speech_dna/domain/speech_dna_text_highlight.dart';
import 'package:enjoy_player/features/speech_dna/presentation/widgets/speech_dna_audio_button.dart';
import 'package:enjoy_player/features/speech_dna/presentation/widgets/speech_dna_round_card.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

EnjoyThemeTokens _buildTokens() {
  final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF));
  return EnjoyThemeTokens.build(scheme);
}

Widget _wrap(Widget child) {
  final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF));
  return ProviderScope(
    child: MaterialApp(
      theme: ThemeData(
        colorScheme: scheme,
        useMaterial3: true,
        extensions: [EnjoyThemeTokens.build(scheme)],
      ),
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: SingleChildScrollView(child: child)),
    ),
  );
}

List<TextSpan> _collectLeafSpans(InlineSpan span) {
  if (span is! TextSpan) return const [];
  final children = span.children;
  if (children == null || children.isEmpty) return [span];
  return [for (final child in children) ..._collectLeafSpans(child)];
}

void main() {
  group('SpeechDnaRoundCard active round', () {
    testWidgets(
      'renders progress badge, highlighted targetWords, drill score, tip, and toggle callback',
      (tester) async {
        tester.view.physicalSize = const Size(1000, 1800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final toggled = <SpeechDnaDrill>[];
        const drills = [
          SpeechDnaDrill(
            index: 3,
            sentence: 'Think through the thick fog.',
            targetWords: ['Think', 'thick'],
            tip: 'Keep airflow steady.',
            score: 72.4,
          ),
          SpeechDnaDrill(
            index: 7,
            sentence: 'Three thin threads.',
            completed: true,
          ),
        ];

        await tester.pumpWidget(
          _wrap(
            SpeechDnaRoundCard(
              round: const SpeechDnaRound(
                id: 'r1',
                targetPhoneme: 'θ',
                status: SpeechDnaRoundStatus.inProgress,
                drills: drills,
              ),
              updatingDrillIndex: null,
              submittingRetest: false,
              savingToCraftSentence: null,
              savedCraftSentences: const {},
              onToggleDrill: toggled.add,
              onCompleteRetest: (_) {},
              onSaveToCraft: (_) {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('1 / 2'), findsOneWidget);
        expect(find.text('72'), findsOneWidget);
        expect(find.text('Keep airflow steady.'), findsOneWidget);
        expect(find.text('Mark done'), findsOneWidget);
        expect(find.text('Done'), findsOneWidget);

        final tokens = _buildTokens();
        final tileFinder = find.byKey(
          const ValueKey<String>('speech-dna-drill-3'),
        );
        final richTexts = tester.widgetList<RichText>(
          find.descendant(of: tileFinder, matching: find.byType(RichText)),
        );
        final highlightedTexts = [
          for (final rt in richTexts)
            for (final span in _collectLeafSpans(rt.text))
              if (span.style?.color == tokens.youInk &&
                  span.style?.decoration == TextDecoration.underline &&
                  span.style?.fontWeight == FontWeight.w600)
                span.text,
        ];
        expect(highlightedTexts, ['Think', 'thick']);
        expect(find.byType(EnjoyCheckbox), findsNWidgets(2));

        final toggleFinder = find.byKey(
          const ValueKey<String>('speech-dna-drill-toggle-3'),
        );
        final doneToggleFinder = find.byKey(
          const ValueKey<String>('speech-dna-drill-toggle-7'),
        );

        final semanticsHandle = tester.ensureSemantics();
        try {
          expect(
            tester.getSemantics(toggleFinder),
            matchesSemantics(
              isButton: true,
              isEnabled: true,
              hasEnabledState: true,
              hasCheckedState: true,
              isChecked: false,
              hasTapAction: true,
              hasFocusAction: true,
              isFocusable: true,
              label: 'Mark done',
            ),
          );
          expect(
            tester.getSemantics(doneToggleFinder),
            matchesSemantics(
              isButton: true,
              isEnabled: true,
              hasEnabledState: true,
              hasCheckedState: true,
              isChecked: true,
              hasTapAction: true,
              hasFocusAction: true,
              isFocusable: true,
              label: 'Done',
            ),
          );
        } finally {
          semanticsHandle.dispose();
        }

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pumpAndSettle();
        expect(toggled.map((d) => d.index), [3]);

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pumpAndSettle();
        expect(toggled.map((d) => d.index), [3, 7]);

        await tester.tap(toggleFinder);
        await tester.pumpAndSettle();

        expect(toggled.map((d) => d.index), [3, 7, 3]);
      },
    );

    testWidgets(
      'shows loading spinner and disables toggle while drill is busy',
      (tester) async {
        final toggled = <SpeechDnaDrill>[];

        await tester.pumpWidget(
          _wrap(
            SpeechDnaRoundCard(
              round: const SpeechDnaRound(
                id: 'r1',
                targetPhoneme: 'θ',
                status: SpeechDnaRoundStatus.inProgress,
                drills: [SpeechDnaDrill(index: 5, sentence: 'Think twice.')],
              ),
              updatingDrillIndex: 5,
              submittingRetest: false,
              savingToCraftSentence: null,
              savedCraftSentences: const {},
              onToggleDrill: toggled.add,
              onCompleteRetest: (_) {},
              onSaveToCraft: (_) {},
            ),
          ),
        );
        await tester.pump();

        final toggleFinder = find.byKey(
          const ValueKey<String>('speech-dna-drill-toggle-5'),
        );
        expect(
          find.descendant(of: toggleFinder, matching: find.byType(LoadingIcon)),
          findsOneWidget,
        );

        await tester.tap(toggleFinder, warnIfMissed: false);
        await tester.pump();
        expect(toggled, isEmpty);
      },
    );
  });

  group('SpeechDnaRoundCard active retest section', () {
    testWidgets(
      'accepts numeric score, submits null when empty, rejects out-of-range scores, and clears on round change',
      (tester) async {
        tester.view.physicalSize = const Size(360, 720);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final submitted = <num?>[];
        Widget buildForRound(String roundId) => _wrap(
          SpeechDnaRoundCard(
            round: SpeechDnaRound(
              id: roundId,
              targetPhoneme: 'θ',
              status: SpeechDnaRoundStatus.inProgress,
              retestSentence: 'Both paths lead north.',
            ),
            updatingDrillIndex: null,
            submittingRetest: false,
            savingToCraftSentence: null,
            savedCraftSentences: const {},
            onToggleDrill: (_) {},
            onCompleteRetest: submitted.add,
            onSaveToCraft: (_) {},
          ),
        );

        await tester.pumpWidget(buildForRound('round-1'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final fieldFinder = find.byKey(
          const ValueKey<String>('speech-dna-retest-score'),
        );
        final completeFinder = find.byKey(
          const ValueKey<String>('speech-dna-complete-retest'),
        );

        await tester.tap(completeFinder);
        await tester.pump();
        expect(submitted.last, isNull);

        await tester.enterText(fieldFinder, '8a4.5');
        await tester.pump();
        expect(tester.widget<TextField>(fieldFinder).controller?.text, '84.5');
        await tester.tap(completeFinder);
        await tester.pump();
        expect(submitted.last, 84.5);

        await tester.enterText(fieldFinder, '150');
        await tester.pump();
        await tester.tap(completeFinder);
        await tester.pump();
        expect(submitted, [null, 84.5]);
        expect(find.text('Enter a score between 0 and 100.'), findsOneWidget);

        await tester.pumpWidget(buildForRound('round-2'));
        await tester.pumpAndSettle();
        expect(tester.widget<TextField>(fieldFinder).controller?.text, '');
        expect(find.text('Enter a score between 0 and 100.'), findsNothing);
        await tester.tap(completeFinder);
        await tester.pump();
        expect(submitted, [null, 84.5, null]);
      },
    );

    testWidgets('keeps wide submit button aligned when scoreError renders', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(800, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final submitted = <num?>[];
      await tester.pumpWidget(
        _wrap(
          SpeechDnaRoundCard(
            round: const SpeechDnaRound(
              id: 'round-wide',
              targetPhoneme: 'θ',
              status: SpeechDnaRoundStatus.inProgress,
              retestSentence: 'Both paths lead north.',
            ),
            updatingDrillIndex: null,
            submittingRetest: false,
            savingToCraftSentence: null,
            savedCraftSentences: const {},
            onToggleDrill: (_) {},
            onCompleteRetest: submitted.add,
            onSaveToCraft: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      final fieldFinder = find.byKey(
        const ValueKey<String>('speech-dna-retest-score'),
      );
      final completeFinder = find.byKey(
        const ValueKey<String>('speech-dna-complete-retest'),
      );
      final buttonBottomBefore = tester.getRect(completeFinder).bottom;
      final fieldBottomBefore = tester.getRect(fieldFinder).bottom;

      await tester.enterText(fieldFinder, '150');
      await tester.pump();
      await tester.tap(completeFinder);
      await tester.pump();

      final errorFinder = find.text('Enter a score between 0 and 100.');
      expect(errorFinder, findsOneWidget);
      final buttonBottomAfter = tester.getRect(completeFinder).bottom;
      final fieldBottomAfter = tester.getRect(fieldFinder).bottom;
      final errorTop = tester.getRect(errorFinder).top;

      expect(buttonBottomAfter, equals(buttonBottomBefore));
      expect(fieldBottomAfter, equals(fieldBottomBefore));
      expect(errorTop, greaterThanOrEqualTo(buttonBottomAfter));
      expect(errorTop, greaterThanOrEqualTo(fieldBottomAfter));
    });

    testWidgets('disables complete button and shows spinner while submitting', (
      tester,
    ) async {
      final submitted = <num?>[];

      await tester.pumpWidget(
        _wrap(
          SpeechDnaRoundCard(
            round: const SpeechDnaRound(
              id: 'round-1',
              targetPhoneme: 'θ',
              status: SpeechDnaRoundStatus.inProgress,
              retestSentence: 'Both paths lead north.',
            ),
            updatingDrillIndex: null,
            submittingRetest: true,
            savingToCraftSentence: null,
            savedCraftSentences: const {},
            onToggleDrill: (_) {},
            onCompleteRetest: submitted.add,
            onSaveToCraft: (_) {},
          ),
        ),
      );
      await tester.pump();

      final completeFinder = find.byKey(
        const ValueKey<String>('speech-dna-complete-retest'),
      );
      expect(
        find.descendant(of: completeFinder, matching: find.byType(LoadingIcon)),
        findsOneWidget,
      );

      await tester.tap(completeFinder, warnIfMissed: false);
      await tester.pump();
      expect(submitted, isEmpty);
    });
  });

  group('SpeechDnaRoundCard completed round', () {
    testWidgets(
      'renders completed badge, read-only drills, scores, delta, and audio buttons',
      (tester) async {
        tester.view.physicalSize = const Size(1000, 1800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          _wrap(
            SpeechDnaRoundCard(
              round: const SpeechDnaRound(
                id: 'done-1',
                targetPhoneme: 'θ',
                status: SpeechDnaRoundStatus.completed,
                baselineScore: 58,
                retestScore: 76,
                baselineRecordingUrl: 'https://example.com/before.wav',
                retestRecordingUrl: 'https://example.com/after.wav',
                drills: [
                  SpeechDnaDrill(
                    index: 0,
                    sentence: 'Think twice.',
                    completed: true,
                  ),
                ],
                retestSentence: 'North wind blows.',
              ),
              updatingDrillIndex: null,
              submittingRetest: false,
              savingToCraftSentence: null,
              savedCraftSentences: const {},
              onToggleDrill: (_) {},
              onCompleteRetest: (_) {},
              onSaveToCraft: (_) {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Completed'), findsOneWidget);
        expect(find.text('1 / 1'), findsNothing);
        expect(
          find.byKey(const ValueKey<String>('speech-dna-drill-toggle-0')),
          findsNothing,
        );
        expect(find.text('Before'), findsOneWidget);
        expect(find.text('58'), findsOneWidget);
        expect(find.byIcon(EnjoyIcons.arrowRightDirectional), findsOneWidget);
        expect(find.text('After'), findsOneWidget);
        expect(find.text('76'), findsOneWidget);
        expect(find.text('+18'), findsOneWidget);
        expect(find.byType(SpeechDnaAudioButton), findsNWidgets(2));
        expect(find.text('Play before'), findsOneWidget);
        expect(find.text('Play after'), findsOneWidget);
      },
    );

    testWidgets('hides audio buttons when recording URLs are absent', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          SpeechDnaRoundCard(
            round: const SpeechDnaRound(
              id: 'done-2',
              targetPhoneme: 'θ',
              status: SpeechDnaRoundStatus.completed,
              baselineScore: 70,
              retestScore: 65,
              delta: -5,
              retestSentence: 'North wind blows.',
            ),
            updatingDrillIndex: null,
            submittingRetest: false,
            savingToCraftSentence: null,
            savedCraftSentences: const {},
            onToggleDrill: (_) {},
            onCompleteRetest: (_) {},
            onSaveToCraft: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('-5'), findsOneWidget);
      expect(find.byType(SpeechDnaAudioButton), findsNothing);
    });

    testWidgets('renders idle, saving, and saved states for save-to-craft', (
      tester,
    ) async {
      final saved = <String>[];
      const sentence = 'Both paths lead north.';
      Widget buildCard({
        String? savingToCraftSentence,
        Set<String> savedCraftSentences = const {},
      }) => _wrap(
        SpeechDnaRoundCard(
          round: const SpeechDnaRound(
            id: 'done-3',
            targetPhoneme: 'θ',
            status: SpeechDnaRoundStatus.completed,
            retestSentence: sentence,
          ),
          updatingDrillIndex: null,
          submittingRetest: false,
          savingToCraftSentence: savingToCraftSentence,
          savedCraftSentences: savedCraftSentences,
          onToggleDrill: (_) {},
          onCompleteRetest: (_) {},
          onSaveToCraft: saved.add,
        ),
      );

      final buttonFinder = find.byKey(
        const ValueKey<String>('speech-dna-save-to-craft'),
      );

      await tester.pumpWidget(buildCard());
      await tester.pumpAndSettle();
      expect(find.text('Save to Craft'), findsOneWidget);
      await tester.tap(buttonFinder);
      await tester.pump();
      expect(saved, [sentence]);

      await tester.pumpWidget(buildCard(savingToCraftSentence: sentence));
      await tester.pump();
      expect(
        find.descendant(of: buttonFinder, matching: find.byType(LoadingIcon)),
        findsOneWidget,
      );
      await tester.tap(buttonFinder, warnIfMissed: false);
      await tester.pump();
      expect(saved, [sentence]);

      await tester.pumpWidget(buildCard(savedCraftSentences: const {sentence}));
      await tester.pumpAndSettle();
      expect(find.text('Saved to Craft'), findsOneWidget);
      await tester.tap(buttonFinder, warnIfMissed: false);
      await tester.pump();
      expect(saved, [sentence]);
    });
  });

  group('splitHighlightedText', () {
    test('handles empty sentence and empty target words', () {
      expect(splitHighlightedText('', ['think']), isEmpty);
      final segments = splitHighlightedText('Think twice.', ['  ', '']);
      expect(segments, hasLength(1));
      expect(segments.single.text, 'Think twice.');
      expect(segments.single.highlighted, isFalse);
    });

    test(
      'matches whole words case-insensitively and prefers longer matches',
      () {
        final segments = splitHighlightedText(
          'Thinking about think and thin.',
          ['thin', 'Think', 'thinking'],
        );

        expect(
          [
            for (final s in segments)
              (text: s.text, highlighted: s.highlighted),
          ],
          [
            (text: 'Thinking', highlighted: true),
            (text: ' about ', highlighted: false),
            (text: 'think', highlighted: true),
            (text: ' and ', highlighted: false),
            (text: 'thin', highlighted: true),
            (text: '.', highlighted: false),
          ],
        );
      },
    );

    test('respects Unicode word boundaries and escapes regex characters', () {
      final unicodeSegments = splitHighlightedText('Café au caféine!', [
        'café',
      ]);
      expect(
        [
          for (final s in unicodeSegments)
            (text: s.text, highlighted: s.highlighted),
        ],
        [
          (text: 'Café', highlighted: true),
          (text: ' au caféine!', highlighted: false),
        ],
      );

      final regexSegments = splitHighlightedText('Use a.b not axb.', ['a.b']);
      expect(
        [
          for (final s in regexSegments)
            (text: s.text, highlighted: s.highlighted),
        ],
        [
          (text: 'Use ', highlighted: false),
          (text: 'a.b', highlighted: true),
          (text: ' not axb.', highlighted: false),
        ],
      );
    });
  });
}
