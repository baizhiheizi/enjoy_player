import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_entry_sentences.dart';

CraftEntryModel _entry({
  required String naturalText,
  String conciseText = '',
  String formalText = '',
  CraftVariant activeVariant = CraftVariant.natural,
  String? alignmentJson,
}) => CraftEntryModel(
  id: 'e1',
  inputKind: CraftInputKind.text,
  inputMode: CraftInputMode.nativeOrMixed,
  sourceText: 'src',
  targetLanguage: 'en-US',
  naturalText: naturalText,
  conciseText: conciseText,
  formalText: formalText,
  activeVariant: activeVariant,
  alignmentJson: alignmentJson,
  createdAt: DateTime.utc(2026, 12, 20),
  updatedAt: DateTime.utc(2026, 12, 20),
);

void main() {
  test('maps two English sentences to aligned start offsets', () {
    final alignment = jsonEncode([
      {'word': 'First', 'startMs': 0, 'endMs': 300},
      {'word': 'sentence', 'startMs': 300, 'endMs': 700},
      {'word': 'Second', 'startMs': 950, 'endMs': 1300},
      {'word': 'one', 'startMs': 1300, 'endMs': 1600},
    ]);
    final sentences = craftAlignedSentencesForEntry(
      _entry(
        naturalText: 'First sentence. Second one!',
        alignmentJson: alignment,
      ),
    );

    expect(sentences, hasLength(2));
    expect(sentences[0].text, 'First sentence.');
    expect(sentences[0].startOffset, Duration.zero);
    expect(sentences[1].text, 'Second one!');
    expect(sentences[1].startOffset, const Duration(milliseconds: 950));
  });

  test('maps unsegmented CJK sentences with sub-word alignment tokens', () {
    final alignment = jsonEncode([
      {'word': '今天', 'startMs': 0, 'endMs': 300},
      {'word': '不错', 'startMs': 300, 'endMs': 700},
      {'word': '我们', 'startMs': 1100, 'endMs': 1400},
      {'word': '走吧', 'startMs': 1400, 'endMs': 1800},
    ]);
    final sentences = craftAlignedSentencesForEntry(
      _entry(naturalText: '今天不错。我们走吧！', alignmentJson: alignment),
    );

    expect(sentences, hasLength(2));
    expect(sentences[0].text, '今天不错。');
    expect(sentences[0].startOffset, Duration.zero);
    expect(sentences[1].text, '我们走吧！');
    expect(sentences[1].startOffset, const Duration(milliseconds: 1100));
  });

  test('returns empty for single-sentence entry', () {
    final alignment = jsonEncode([
      {'word': 'Only', 'startMs': 0, 'endMs': 250},
      {'word': 'one', 'startMs': 250, 'endMs': 500},
    ]);
    expect(
      craftAlignedSentencesForEntry(
        _entry(naturalText: 'Only one.', alignmentJson: alignment),
      ),
      isEmpty,
    );
  });

  test('returns empty when active variant text does not match alignment', () {
    final alignment = jsonEncode([
      {'word': 'First', 'startMs': 0, 'endMs': 300},
      {'word': 'sentence', 'startMs': 300, 'endMs': 700},
      {'word': 'Second', 'startMs': 950, 'endMs': 1300},
      {'word': 'one', 'startMs': 1300, 'endMs': 1600},
    ]);
    expect(
      craftAlignedSentencesForEntry(
        _entry(
          naturalText: 'First sentence. Second one!',
          formalText: 'Initial remark. Follow-up statement.',
          activeVariant: CraftVariant.formal,
          alignmentJson: alignment,
        ),
      ),
      isEmpty,
    );
  });

  test('returns empty for invalid or negative alignment timestamps', () {
    expect(
      craftAlignedSentencesForEntry(
        _entry(naturalText: 'One. Two.', alignmentJson: 'not-json'),
      ),
      isEmpty,
    );
    expect(
      craftAlignedSentencesForEntry(
        _entry(
          naturalText: 'One. Two.',
          alignmentJson: jsonEncode([
            {'word': 'One', 'startMs': -10, 'endMs': 100},
            {'word': 'Two', 'startMs': 200, 'endMs': 400},
          ]),
        ),
      ),
      isEmpty,
    );
  });

  test(
    'memoizes aligned sentences by (activeVariant, text, alignmentJson)',
    () {
      final alignment = jsonEncode([
        {'word': 'Memo', 'startMs': 0, 'endMs': 300},
        {'word': 'one', 'startMs': 300, 'endMs': 600},
        {'word': 'Memo', 'startMs': 900, 'endMs': 1200},
        {'word': 'two', 'startMs': 1200, 'endMs': 1500},
      ]);
      final entryA = _entry(
        naturalText: 'Memo one. Memo two!',
        formalText: 'Other one. Other two.',
        alignmentJson: alignment,
      );
      final entryB = _entry(
        naturalText: 'Memo one. Memo two!',
        formalText: 'Other one. Other two.',
        alignmentJson: alignment,
      );

      final first = craftAlignedSentencesForEntry(entryA);
      final second = craftAlignedSentencesForEntry(entryB);
      expect(identical(first, second), isTrue);

      final missVariant = craftAlignedSentencesForEntry(
        entryA.copyWith(activeVariant: CraftVariant.formal),
      );
      expect(missVariant, isEmpty);
      expect(
        identical(
          missVariant,
          craftAlignedSentencesForEntry(
            entryB.copyWith(activeVariant: CraftVariant.formal),
          ),
        ),
        isTrue,
      );

      final differentAlignment = jsonEncode([
        {'word': 'Memo', 'startMs': 0, 'endMs': 300},
        {'word': 'one', 'startMs': 300, 'endMs': 600},
        {'word': 'Memo', 'startMs': 1500, 'endMs': 1800},
        {'word': 'two', 'startMs': 1800, 'endMs': 2100},
      ]);
      final missAlignment = craftAlignedSentencesForEntry(
        entryA.copyWith(alignmentJson: differentAlignment),
      );
      expect(identical(first, missAlignment), isFalse);
      expect(missAlignment[1].startOffset, const Duration(milliseconds: 1500));

      final explicitText = craftAlignedSentencesForEntry(
        entryA,
        text: 'Memo one. Memo two!',
      );
      expect(identical(first, explicitText), isTrue);
    },
  );
}
