@Tags(['perf'])
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:enjoy_player/data/api/case_conversion.dart';
import 'package:enjoy_player/data/api/json_isolate.dart';
import 'package:flutter_test/flutter_test.dart';

Object? _legacyDecodeJsonToCamel(Uint8List bytes) {
  final str = utf8.decode(bytes);
  final decoded = jsonDecode(str);
  return _legacyConvertKeysToCamel(decoded);
}

String _legacySnakeToCamelToken(String input) {
  if (!input.contains('_')) return input;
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

dynamic _legacyConvertKeysToCamel(Object? value) {
  if (value is Map) {
    return value.map<String, dynamic>(
      (k, v) => MapEntry(
        k is String ? _legacySnakeToCamelToken(k) : '$k',
        _legacyConvertKeysToCamel(v),
      ),
    );
  }
  if (value is List) {
    return value.map(_legacyConvertKeysToCamel).toList();
  }
  return value;
}

void main() {
  test('bench (local only): 2000-row sync JSON bytes decode + camelCase', () {
    final mode = Platform.environment['JSON_DECODE_BENCH_MODE'] ?? 'bytes';
    final payload = List.generate(
      2000,
      (i) => {
        'id': 'rec-$i',
        'target_type': 'Video',
        'target_id': 'vid-${i % 20}',
        'reference_start': i * 1000,
        'reference_duration': 1500,
        'reference_text': 'Sample sentence number $i for alignment',
        'language': 'en',
        'pronunciation_score': 91,
        'created_at': '2026-06-01T00:00:00.000Z',
        'updated_at': '2026-06-01T00:00:00.000Z',
        'server_updated_at': '2026-06-01T00:00:00.000Z',
      },
    );
    final bytes = Uint8List.fromList(utf8.encode(jsonEncode(payload)));

    decodeJsonBytesToCamel(bytes);
    _legacyDecodeJsonToCamel(bytes);

    final rounds = <double>[];
    var sink = 0;
    for (var r = 0; r < 3; r++) {
      final sw = Stopwatch()..start();
      for (var i = 0; i < 10; i++) {
        final out =
            (mode == 'legacy'
                    ? _legacyDecodeJsonToCamel(bytes)
                    : decodeJsonBytesToCamel(bytes))
                as List<dynamic>;
        sink += out.length;
      }
      sw.stop();
      rounds.add(sw.elapsedMicroseconds / 1000.0);
    }
    // ignore: avoid_print
    print(
      'json decode+camel ($mode, 2000 rows x10): '
      '(${rounds.map((v) => v.toStringAsFixed(2)).join(', ')}) ms sink=$sink',
    );
    expect(sink, 60000);
    expect(convertKeysToCamel({'target_id': '1'}), {'targetId': '1'});
  }, skip: 'Local-only microbenchmark; run with --run-skipped.');
}
