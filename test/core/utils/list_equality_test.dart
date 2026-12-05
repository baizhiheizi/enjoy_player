import 'package:enjoy_player/core/utils/list_equality.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('listEquals', () {
    test('empty lists are equal', () {
      expect(listEquals<String>([], []), isTrue);
    });

    test('same elements in same order are equal', () {
      expect(listEquals(['a', 'b'], ['a', 'b']), isTrue);
    });

    test('different lengths are unequal', () {
      expect(listEquals(['a'], ['a', 'b']), isFalse);
    });

    test('same length with a differing element is unequal', () {
      expect(listEquals(['a', 'b'], ['a', 'c']), isFalse);
    });

    test('order matters', () {
      expect(listEquals(['a', 'b'], ['b', 'a']), isFalse);
    });

    test('identical references are equal without element comparison', () {
      final list = ['a'];
      expect(listEquals(list, list), isTrue);
    });

    test('elements without value equality compare by identity', () {
      final a = Object();
      final b = Object();
      expect(listEquals([a], [a]), isTrue);
      expect(listEquals([a], [b]), isFalse);
    });
  });

  group('setEquals', () {
    test('empty sets are equal', () {
      expect(setEquals<String>({}, {}), isTrue);
    });

    test('same contents in different iteration order are equal', () {
      expect(setEquals({'a', 'b'}, {'b', 'a'}), isTrue);
    });

    test('different lengths are unequal', () {
      expect(setEquals({'a'}, {'a', 'b'}), isFalse);
    });

    test('same length with a missing element is unequal', () {
      expect(setEquals({'a', 'b'}, {'a', 'c'}), isFalse);
    });

    test('identical references are equal without membership probing', () {
      final set = {'a'};
      expect(setEquals(set, set), isTrue);
    });

    test('identity-== element types still compare by content', () {
      expect(setEquals<String>({'a'}, {'a'}), isTrue);
      expect(setEquals<String>({'a'}, {'b'}), isFalse);
    });
  });
}
