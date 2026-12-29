import 'package:enjoy_player/features/craft/domain/craft_draft.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/domain/craft_request.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CraftRequest length and split gates', () {
    test('meetsCraftMinTextLength accepts >= 2 CJK chars', () {
      expect(meetsCraftMinTextLength('你好'), isTrue);
      expect(meetsCraftMinTextLength('排期太紧'), isTrue);
      expect(meetsCraftMinTextLength('好'), isFalse);
      expect(meetsCraftMinTextLength('  好  '), isFalse);
      expect(meetsCraftMinTextLength('あア'), isTrue);
    });

    test('meetsCraftMinTextLength accepts >= 4 non-CJK chars', () {
      expect(meetsCraftMinTextLength('sure'), isTrue);
      expect(meetsCraftMinTextLength('go on'), isTrue);
      expect(meetsCraftMinTextLength('hi'), isFalse);
      expect(meetsCraftMinTextLength('yes'), isFalse);
    });

    test('isCraftLongText triggers above 250 chars or 3 sentences', () {
      expect(isCraftLongText('Short sentence one. Sentence two.'), isFalse);
      expect(isCraftLongText('One. Two. Three.'), isFalse);
      expect(isCraftLongText('One. Two. Three. Four.'), isTrue);
      expect(isCraftLongText('a' * 251), isTrue);
      expect(isCraftLongText('a' * 250), isFalse);
      expect(craftMaxLongPassageChars, 10000);
      expect(craftMaxTextLength, 10000);
    });

    test(
      'toggleCraftContextChip toggles case-insensitively and enforces maxChars',
      () {
        expect(toggleCraftContextChip('', 'Casual'), 'Casual');
        expect(
          toggleCraftContextChip('Casual', 'Workplace'),
          'Casual, Workplace',
        );
        expect(
          toggleCraftContextChip('Casual, Workplace', 'casual'),
          'Workplace',
        );
        expect(
          toggleCraftContextChip('a' * 198, 'Polite', maxChars: 200),
          'a' * 198,
        );
      },
    );

    test(
      'isReRewriteWaiverActiveAt respects server flag and 5-minute window',
      () {
        final createdAt = DateTime.utc(2026, 12, 29, 10, 0);
        final entry = CraftEntryModel(
          id: 'w1',
          inputKind: CraftInputKind.text,
          inputMode: CraftInputMode.nativeOrMixed,
          sourceText: 'test source',
          reRewriteWaiverAvailable: true,
          targetLanguage: 'en-US',
          naturalText: 'Test.',
          conciseText: '',
          formalText: '',
          createdAt: createdAt,
          updatedAt: createdAt,
        );
        expect(
          entry.isReRewriteWaiverActiveAt(
            createdAt.add(const Duration(minutes: 4)),
          ),
          isTrue,
        );
        expect(
          entry.isReRewriteWaiverActiveAt(
            createdAt.add(const Duration(minutes: 6)),
          ),
          isFalse,
        );
        expect(
          entry
              .copyWith(reRewriteWaiverAvailable: false)
              .isReRewriteWaiverActiveAt(
                createdAt.add(const Duration(minutes: 1)),
              ),
          isFalse,
        );
      },
    );
  });
}
