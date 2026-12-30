import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'helpers/temp_dir_cleanup.dart';

const _scriptPath = '.github/scripts/check_coverage_gate.sh';

Future<ProcessResult> _runGate(String lcovPath, {String? minCoverage}) {
  return Process.run(
    'bash',
    [_scriptPath, lcovPath],
    environment: {if (minCoverage != null) 'MIN_COVERAGE': minCoverage},
  );
}

void main() {
  late Directory scratch;

  setUp(() async {
    scratch = await Directory.systemTemp.createTemp('coverage_gate_');
  });

  tearDown(() async {
    deleteTempDir(scratch);
  });

  File writeLcov(String content) {
    final file = File('${scratch.path}/lcov.info')..writeAsStringSync(content);
    return file;
  }

  test('excludes generated and app_localizations files from LF/LH', () async {
    final lcov = writeLcov('''
TN:
SF:lib/features/authored.dart
LF:10
LH:8
end_of_record
SF:lib/features/model.g.dart
LF:100
LH:0
end_of_record
SF:lib/features/state.freezed.dart
LF:50
LH:0
end_of_record
SF:lib/l10n/app_localizations.dart
LF:80
LH:0
end_of_record
SF:./lib/l10n/app_localizations_en.dart
LF:40
LH:0
end_of_record
SF:/abs/workspace/lib/l10n/app_localizations_zh.dart
LF:40
LH:0
end_of_record
''');

    final result = await _runGate(lcov.path, minCoverage: '75');
    expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
    expect(result.stdout.toString(), contains('8/10 lines (80.00%)'));
  });

  test('does not exclude generated inflation from failing the floor', () async {
    final lcov = writeLcov('''
SF:lib/features/authored.dart
LF:10
LH:5
end_of_record
SF:lib/features/huge.g.dart
LF:90
LH:90
end_of_record
''');

    final result = await _runGate(lcov.path, minCoverage: '60');
    expect(result.exitCode, 1);
    expect(result.stdout.toString(), contains('5/10 lines (50.00%)'));
    expect(result.stderr.toString(), contains('50.00% is below 60%'));
  });

  test(
    'keeps authored files whose paths only resemble excluded names',
    () async {
      final lcov = writeLcov('''
SF:lib/features/app_localizations_helper.dart
LF:10
LH:7
end_of_record
SF:lib/features/foo.g.dart.helper.dart
LF:10
LH:7
end_of_record
SF:lib\\l10n\\app_localizations_ja.dart
LF:50
LH:0
end_of_record
''');

      final result = await _runGate(lcov.path, minCoverage: '60');
      expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
      expect(result.stdout.toString(), contains('14/20 lines (70.00%)'));
    },
  );

  test('fails when only generated records are present', () async {
    final lcov = writeLcov('''
SF:lib/data/db/app_database.g.dart
LF:100
LH:100
end_of_record
SF:lib/l10n/app_localizations_ar.dart
LF:100
LH:100
end_of_record
''');

    final result = await _runGate(lcov.path, minCoverage: '60');
    expect(result.exitCode, 1);
    expect(result.stderr.toString(), contains('no line records'));
  });

  test('handles consecutive SF blocks without end_of_record', () async {
    final lcov = writeLcov('''
SF:lib/features/one.g.dart
LF:20
LH:0
SF:lib/features/two.dart
LF:10
LH:9
end_of_record
''');

    final result = await _runGate(lcov.path, minCoverage: '80');
    expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
    expect(result.stdout.toString(), contains('9/10 lines (90.00%)'));
  });
}
