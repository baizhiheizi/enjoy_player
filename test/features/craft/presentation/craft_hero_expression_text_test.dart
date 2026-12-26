import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_hero_expression_text.dart';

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
}
