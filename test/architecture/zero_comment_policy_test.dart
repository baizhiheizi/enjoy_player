import 'package:flutter_test/flutter_test.dart';

import '_arch_scanner.dart';

void main() {
  final scanner = ArchScanner();

  test('zero non-directive comments in lib/, test/, and authored packages', () {
    final files = <String>[
      ...scanner.libFiles,
      ...scanner.testFiles,
      ...scanner.packageAuthoredFiles,
    ];
    expect(files.length, greaterThan(1500));

    final violations = <CommentViolation>[
      for (final file in files) ...scanner.findCommentViolations(file),
    ];

    expect(
      violations,
      isEmpty,
      reason:
          'Only /// contract dartdoc and analyzer/formatter directives '
          '(// ignore:, // ignore_for_file:, // coverage:ignore, '
          '// dart format off/on) are allowed:\n'
          '${violations.join('\n')}',
    );
  });
}
