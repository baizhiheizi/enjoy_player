/// Tests for the recursive camelCase ↔ snake_case key conversion helpers used
/// by [ApiClient] and friends to bridge the JSON-over-HTTP seam with the
/// Dart codebase's snake_case domain types.
library;

import 'package:enjoy_player/data/api/case_conversion.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('convertKeysToSnake', () {
    test('renames top-level camelCase keys to snake_case', () {
      final result = convertKeysToSnake({'userId': 1, 'firstName': 'Alice'});
      expect(result, {'user_id': 1, 'first_name': 'Alice'});
    });

    test('passes through single-word lowercase keys unchanged', () {
      expect(convertKeysToSnake({'id': 1, 'name': 'x'}), {
        'id': 1,
        'name': 'x',
      });
    });

    test('recurses into nested maps', () {
      final result = convertKeysToSnake({
        'userData': {'firstName': 'Alice', 'lastName': 'Doe'},
      });
      expect(result, {
        'user_data': {'first_name': 'Alice', 'last_name': 'Doe'},
      });
    });

    test('recurses into lists of maps', () {
      final result = convertKeysToSnake({
        'items': [
          {'userId': 1, 'firstName': 'Alice'},
          {'userId': 2, 'firstName': 'Bob'},
        ],
      });
      expect(result, {
        'items': [
          {'user_id': 1, 'first_name': 'Alice'},
          {'user_id': 2, 'first_name': 'Bob'},
        ],
      });
    });

    test('preserves list order and scalar list contents', () {
      final result = convertKeysToSnake({
        'scores': [10, 20, 30],
        'flags': [true, false],
      });
      expect(result, {
        'scores': [10, 20, 30],
        'flags': [true, false],
      });
    });

    test('preserves non-string map keys verbatim', () {
      final input = <dynamic, dynamic>{1: 'a', 'userId': 2};
      final result = convertKeysToSnake(input);
      expect(result[1], 'a');
      expect(result['user_id'], 2);
    });

    test('returns scalar values unchanged', () {
      expect(convertKeysToSnake('hello'), 'hello');
      expect(convertKeysToSnake(42), 42);
      expect(convertKeysToSnake(null), null);
      expect(convertKeysToSnake(true), true);
    });

    test('handles empty map and empty list inputs', () {
      expect(convertKeysToSnake(<String, dynamic>{}), <String, dynamic>{});
      expect(convertKeysToSnake(<dynamic>[]), <dynamic>[]);
    });

    test('handles deeply nested mixed structure', () {
      final input = {
        'userData': {
          'firstName': 'Alice',
          'addresses': [
            {'streetName': 'Main St', 'zipCode': 12345},
          ],
        },
        'createdAt': '2026-06-25T08:00:00Z',
      };
      final result = convertKeysToSnake(input);
      expect(result, {
        'user_data': {
          'first_name': 'Alice',
          'addresses': [
            {'street_name': 'Main St', 'zip_code': 12345},
          ],
        },
        'created_at': '2026-06-25T08:00:00Z',
      });
    });

    test('preserves non-ASCII key characters unchanged', () {
      final result = convertKeysToSnake({'caféName': 1, 'naïve': 2});
      expect(result['caféName'], 1);
      expect(result['naïve'], 2);
    });
  });

  group('convertKeysToCamel', () {
    test('renames top-level snake_case keys to camelCase', () {
      final result = convertKeysToCamel({'user_id': 1, 'first_name': 'Alice'});
      expect(result, {'userId': 1, 'firstName': 'Alice'});
    });

    test('passes through single-word lowercase keys unchanged', () {
      expect(convertKeysToCamel({'id': 1, 'name': 'x'}), {
        'id': 1,
        'name': 'x',
      });
    });

    test('recurses into nested maps', () {
      final result = convertKeysToCamel({
        'user_data': {'first_name': 'Alice', 'last_name': 'Doe'},
      });
      expect(result, {
        'userData': {'firstName': 'Alice', 'lastName': 'Doe'},
      });
    });

    test('recurses into lists of maps', () {
      final result = convertKeysToCamel({
        'items': [
          {'user_id': 1, 'first_name': 'Alice'},
          {'user_id': 2, 'first_name': 'Bob'},
        ],
      });
      expect(result, {
        'items': [
          {'userId': 1, 'firstName': 'Alice'},
          {'userId': 2, 'firstName': 'Bob'},
        ],
      });
    });

    test('preserves list order and scalar list contents', () {
      final result = convertKeysToCamel({
        'scores': [10, 20, 30],
        'flags': [true, false],
      });
      expect(result, {
        'scores': [10, 20, 30],
        'flags': [true, false],
      });
    });

    test('preserves non-string map keys verbatim', () {
      final input = <dynamic, dynamic>{1: 'a', 'user_id': 2};
      final result = convertKeysToCamel(input);
      expect(result[1], 'a');
      expect(result['userId'], 2);
    });

    test('returns scalar values unchanged', () {
      expect(convertKeysToCamel('hello'), 'hello');
      expect(convertKeysToCamel(42), 42);
      expect(convertKeysToCamel(null), null);
      expect(convertKeysToCamel(true), true);
    });

    test('handles empty map and empty list inputs', () {
      expect(convertKeysToCamel(<String, dynamic>{}), <String, dynamic>{});
      expect(convertKeysToCamel(<dynamic>[]), <dynamic>[]);
    });

    test('collapses consecutive underscores between segments', () {
      final result = convertKeysToCamel({'user__id': 1});
      expect(result, {'userId': 1});
    });
  });

  group('round-trip convertKeysToSnake → convertKeysToCamel', () {
    test('is the identity for simple camelCase maps', () {
      const input = {'userId': 1, 'firstName': 'Alice'};
      final roundTripped = convertKeysToCamel(convertKeysToSnake(input));
      expect(roundTripped, input);
    });

    test('is the identity for nested mixed structures', () {
      final input = {
        'userData': {
          'firstName': 'Alice',
          'addresses': [
            {'streetName': 'Main St', 'zipCode': 12345},
          ],
        },
        'createdAt': '2026-06-25T08:00:00Z',
      };
      final roundTripped = convertKeysToCamel(convertKeysToSnake(input));
      expect(roundTripped, input);
    });
  });

  group('typed Map<String, dynamic> output and edge parity', () {
    String legacyCamelToSnake(String input) {
      final b = StringBuffer();
      for (var i = 0; i < input.length; i++) {
        final code = input.codeUnitAt(i);
        if (code >= 0x80) return input;
        final isUpperAscii = code >= 0x41 && code <= 0x5A;
        if (isUpperAscii && i > 0) {
          b.write('_');
        }
        b.writeCharCode(isUpperAscii ? code + 0x20 : code);
      }
      return b.toString();
    }

    String legacySnakeToCamel(String input) {
      final parts = input.split('_');
      if (parts.isEmpty) return input;
      final b = StringBuffer(parts.first);
      for (var i = 1; i < parts.length; i++) {
        final p = parts[i];
        if (p.isEmpty) continue;
        final firstCode = p.codeUnitAt(0);
        b.writeCharCode(
          firstCode >= 0x61 && firstCode <= 0x7A ? firstCode - 0x20 : firstCode,
        );
        if (p.length > 1) {
          b.write(p.substring(1));
        }
      }
      return b.toString();
    }

    dynamic legacyConvert(Object? value, String Function(String) fn) {
      if (value is Map) {
        return value.map<dynamic, dynamic>(
          (k, v) => MapEntry(k is String ? fn(k) : k, legacyConvert(v, fn)),
        );
      }
      if (value is List) {
        return value.map((e) => legacyConvert(e, fn)).toList();
      }
      return value;
    }

    test(
      'returns Map<String, dynamic> at every level when keys are strings',
      () {
        final snakePage = <dynamic, dynamic>{
          'next_cursor': 'abc',
          'items': [
            <dynamic, dynamic>{
              'id': '1',
              'created_at': '2026-01-01',
              'nested_meta': <String, dynamic>{'word_count': 42},
            },
          ],
        };

        final camel = convertKeysToCamel(snakePage);
        expect(camel, isA<Map<String, dynamic>>());
        final items = (camel as Map<String, dynamic>)['items'] as List<dynamic>;
        expect(items.first, isA<Map<String, dynamic>>());
        final first = items.first as Map<String, dynamic>;
        expect(first['nestedMeta'], isA<Map<String, dynamic>>());

        final backToSnake = convertKeysToSnake(camel);
        expect(backToSnake, isA<Map<String, dynamic>>());
        final backItems =
            (backToSnake as Map<String, dynamic>)['items'] as List<dynamic>;
        expect(backItems.first, isA<Map<String, dynamic>>());
      },
    );

    test('matches legacy recursive output on mixed edge inputs', () {
      final samples = <Object?>[
        {
          'id': 'x',
          'user_id': 1,
          'UserId': 2,
          '_leading': true,
          'trailing_': false,
          'double__bar': 3,
          'Aé': 4,
          'nested': [
            {'snake_key': 'v', 'camelKey': 'w', 'plain': 0},
          ],
        },
        <dynamic, dynamic>{1: 'int-key', 'mixed_key': 'val'},
      ];

      for (final sample in samples) {
        expect(
          convertKeysToCamel(sample),
          equals(legacyConvert(sample, legacySnakeToCamel)),
        );
        expect(
          convertKeysToSnake(sample),
          equals(legacyConvert(sample, legacyCamelToSnake)),
        );
      }
    });

    test('microbenchmark: 50-item sync page convertKeysToCamel', () {
      final page = <String, dynamic>{
        'next_cursor': 'cursor-50',
        'has_more': true,
        'items': List.generate(
          50,
          (i) => <String, dynamic>{
            'id': 'item-$i',
            'target_type': 'Video',
            'target_id': 'vid-$i',
            'reference_start': i * 1000,
            'reference_duration': 1500,
            'language': 'en',
            'pronunciation_score': 88,
            'created_at': '2026-01-01T00:00:00Z',
            'updated_at': '2026-01-01T00:00:00Z',
            'server_updated_at': '2026-01-01T00:00:00Z',
          },
        ),
      };
      for (var i = 0; i < 50; i++) {
        convertKeysToCamel(page);
      }
      final sw = Stopwatch()..start();
      var sink = 0;
      for (var i = 0; i < 500; i++) {
        final converted = convertKeysToCamel(page) as Map<String, dynamic>;
        sink += (converted['items'] as List<dynamic>).length;
      }
      sw.stop();
      // ignore: avoid_print
      print(
        'case_conversion 500x50-item page: ${sw.elapsedMilliseconds}ms ($sink)',
      );
      expect(sw.elapsedMilliseconds, lessThan(2000));
    }, skip: 'Local-only microbenchmark; run with --run-skipped.');
  });
}
