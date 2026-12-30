import 'dart:collection';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '_arch_scanner.dart';

final RegExp _memberAccessPattern = RegExp(
  r'(?:\.|\?\.)\s*([A-Za-z_][A-Za-z0-9_]*)\b',
);

Set<String> _messageKeys(Map<String, dynamic> arb) => {
  for (final key in arb.keys)
    if (!key.startsWith('@')) key,
};

Map<String, dynamic> _readJsonMap(ArchScanner scanner, String relativePath) {
  final raw = scanner.readText(relativePath);
  return jsonDecode(raw) as Map<String, dynamic>;
}

void main() {
  final scanner = ArchScanner();

  test('every authored lib/ file is reachable from lib/main.dart', () {
    const entry = 'lib/main.dart';
    final allLib = scanner.allLibFiles.toSet();
    final visited = <String>{entry};
    final queue = Queue<String>()..add(entry);

    while (queue.isNotEmpty) {
      final current = queue.removeFirst();
      for (final d in scanner.directivesOf(current)) {
        final target = scanner.resolveDirectivePath(current, d.uri);
        if (target == null || !allLib.contains(target)) continue;
        if (visited.add(target)) queue.add(target);
      }
    }

    final unreachable = <String>[
      for (final file in scanner.libFiles)
        if (!visited.contains(file)) file,
    ];

    expect(
      unreachable,
      isEmpty,
      reason:
          'Unreachable authored lib/ files from $entry:\n'
          '${unreachable.join('\n')}',
    );
  });

  test(
    'all app_en.arb keys are referenced in lib/ and ARBs have no orphans',
    () {
      final enKeys = _messageKeys(_readJsonMap(scanner, 'lib/l10n/app_en.arb'));
      expect(enKeys.length, greaterThan(500));

      final memberAccesses = <String>{};
      for (final file in scanner.libFiles) {
        final code = scanner.codeOnly(file);
        for (final match in _memberAccessPattern.allMatches(code)) {
          memberAccesses.add(match.group(1)!);
        }
      }

      final unusedKeys = <String>[
        for (final key in enKeys)
          if (!memberAccesses.contains(key)) key,
      ]..sort();

      expect(
        unusedKeys,
        isEmpty,
        reason:
            'Unused l10n keys in lib/l10n/app_en.arb:\n'
            '${unusedKeys.join('\n')}',
      );

      final l10nDir = Directory(p.join(scanner.root.path, 'lib/l10n'));
      final orphanKeys = <String>[];
      for (final entity in l10nDir.listSync()) {
        if (entity is! File) continue;
        final name = p.basename(entity.path);
        if (!name.startsWith('app_') || !name.endsWith('.arb')) continue;
        if (name == 'app_en.arb') continue;
        final keys = _messageKeys(_readJsonMap(scanner, 'lib/l10n/$name'));
        final extras = keys.difference(enKeys).toList()..sort();
        for (final extra in extras) {
          orphanKeys.add('lib/l10n/$name: $extra');
        }
      }

      expect(
        orphanKeys,
        isEmpty,
        reason: 'Orphan keys absent from app_en.arb:\n${orphanKeys.join('\n')}',
      );

      final untranslated = _readJsonMap(
        scanner,
        'tool/untranslated_messages.json',
      );
      expect(
        untranslated,
        isEmpty,
        reason: 'tool/untranslated_messages.json must remain {}.',
      );
    },
  );
}
