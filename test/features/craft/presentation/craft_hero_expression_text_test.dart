import 'dart:convert';

import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_entry_ipa.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_hero_expression_text.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forced_alignment/forced_alignment.dart';
import 'package:material_ui/material_ui.dart';

CraftEntryModel _repeatedWordEntry() => CraftEntryModel(
  id: 'entry-repeat',
  inputKind: CraftInputKind.text,
  inputMode: CraftInputMode.nativeOrMixed,
  sourceText: 'repeat',
  targetLanguage: 'en-US',
  naturalText: 'Go now. Go later.',
  conciseText: 'Go.',
  formalText: 'Proceed now. Proceed later.',
  alignmentJson: jsonEncode([
    {
      'word': 'Go',
      'startMs': 0,
      'endMs': 250,
      'phones': ['g', 'oʊ'],
    },
    {
      'word': 'now',
      'startMs': 300,
      'endMs': 600,
      'phones': ['n', 'aʊ'],
    },
    {
      'word': 'Go',
      'startMs': 1500,
      'endMs': 1750,
      'phones': ['g', 'oʊ'],
    },
    {
      'word': 'later',
      'startMs': 1800,
      'endMs': 2200,
      'phones': ['l', 'eɪ', 't', 'ɚ'],
    },
  ]),
  createdAt: DateTime.utc(2026, 12, 7, 9),
  updatedAt: DateTime.utc(2026, 12, 7, 9),
);

Widget _wrap(Widget child) {
  final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF));
  return MaterialApp(
    theme: ThemeData(
      colorScheme: scheme,
      extensions: [EnjoyThemeTokens.build(scheme)],
    ),
    home: Scaffold(body: child),
  );
}

void main() {
  testWidgets(
    'repeated tokens keep accurate sentence offsets across rebuilds without Builder wrappers',
    (tester) async {
      final entry = _repeatedWordEntry();
      final tapped = <Duration>[];

      Widget buildWidget() => _wrap(
        CraftHeroExpressionText(
          entry: entry,
          text: entry.naturalText,
          isWide: false,
          showIpa: true,
          onTapFlaggedWord: (_) {},
          onTapSentence: tapped.add,
        ),
      );

      await tester.pumpWidget(buildWidget());
      expect(
        find.descendant(of: find.byType(Wrap), matching: find.byType(Builder)),
        findsNothing,
      );

      await tester.tap(find.text('Go').at(0));
      await tester.tap(find.text('Go').at(1));
      expect(tapped, const [Duration.zero, Duration(milliseconds: 1500)]);

      tapped.clear();
      await tester.pumpWidget(buildWidget());
      await tester.tap(find.text('Go').at(1));
      await tester.tap(find.text('Go').at(0));
      expect(tapped, const [Duration(milliseconds: 1500), Duration.zero]);
    },
  );

  testWidgets(
    'IPA mode wraps ruby layout in SelectionArea with >=8px spacing and 12px runSpacing',
    (tester) async {
      final entry = _repeatedWordEntry();
      await tester.pumpWidget(
        _wrap(
          CraftHeroExpressionText(
            entry: entry,
            text: entry.naturalText,
            isWide: false,
            showIpa: true,
            onTapFlaggedWord: (_) {},
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(SelectionArea), findsOneWidget);
      final wrap = tester.widget<Wrap>(find.byType(Wrap));
      expect(wrap.spacing, greaterThanOrEqualTo(8));
      expect(wrap.runSpacing, 12);
    },
  );

  testWidgets(
    'concise and formal variants derive fallback IPA when showIpa is enabled',
    (tester) async {
      clearCraftPhonemizeCacheForTest();
      addTearDown(clearCraftPhonemizeCacheForTest);

      final entry = _repeatedWordEntry().copyWith(
        activeVariant: CraftVariant.concise,
      );
      await tester.pumpWidget(
        _wrap(
          CraftHeroExpressionText(
            entry: entry,
            text: entry.conciseText,
            isWide: false,
            showIpa: true,
            onTapFlaggedWord: (_) {},
            phonemizeVariant: (text, language) async => const [
              PhonemeWord(text: 'Go', phones: ['ɡ', 'oʊ']),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Go.'), findsOneWidget);
      expect(find.text('goʊ'), findsOneWidget);
      expect(find.byType(SelectionArea), findsOneWidget);
    },
  );
}
