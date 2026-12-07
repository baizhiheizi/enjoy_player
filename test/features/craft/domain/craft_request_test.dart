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
    });
  });
}
