import 'package:flutter_test/flutter_test.dart';

import '_arch_scanner.dart';

const int _maxLibFileLines = 500;

void main() {
  final scanner = ArchScanner();

  test(
    'every authored non-generated lib/ file is <= $_maxLibFileLines lines',
    () {
      final offenders = <String>[];
      for (final file in scanner.libFiles) {
        final lineCount = scanner.readLines(file).length;
        if (lineCount > _maxLibFileLines) {
          offenders.add('$file ($lineCount lines)');
        }
      }

      expect(
        offenders,
        isEmpty,
        reason:
            'Authored lib/ files must stay at or below $_maxLibFileLines lines '
            'with zero exemptions:\n'
            '${offenders.join('\n')}',
      );
    },
  );
}
