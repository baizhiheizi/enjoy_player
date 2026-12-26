import 'package:flutter_test/flutter_test.dart';

import '_arch_scanner.dart';

const List<String> _tierARules = [
  'always_declare_return_types',
  'avoid_void_async',
  'literal_only_boolean_expressions',
  'eol_at_end_of_file',
  'avoid_bool_literals_in_conditional_expressions',
  'sized_box_shrink_expand',
  'prefer_final_in_for_each',
  'use_is_even_rather_than_modulo',
  'noop_primitive_operations',
  'avoid_type_to_string',
  'use_truncating_division',
  'unnecessary_await_in_return',
  'combinators_ordering',
  'deprecated_consistency',
  'avoid_unused_constructor_parameters',
  'use_named_constants',
  'unnecessary_breaks',
];

const Set<String> _flutterOnlyRules = {'use_build_context_synchronously'};

const List<String> _packageOptionsPaths = [
  'packages/azure_speech/analysis_options.yaml',
  'packages/forced_alignment/analysis_options.yaml',
];

Map<String, String> _parseYamlSectionMap(
  List<String> lines, {
  required String section,
  required String subsection,
}) {
  final result = <String, String>{};
  var inSection = false;
  var sectionIndent = -1;
  var inSubsection = false;
  var subsectionIndent = -1;

  for (final rawLine in lines) {
    final hashIndex = rawLine.indexOf('#');
    final line = hashIndex == -1 ? rawLine : rawLine.substring(0, hashIndex);
    final trimmed = line.trim();
    if (trimmed.isEmpty) continue;
    final indent = line.length - line.trimLeft().length;

    if (!inSection) {
      if (indent == 0 && trimmed == '$section:') {
        inSection = true;
        sectionIndent = indent;
      }
      continue;
    }

    if (indent <= sectionIndent) {
      inSection = false;
      inSubsection = false;
      if (indent == 0 && trimmed == '$section:') {
        inSection = true;
        sectionIndent = indent;
      }
      continue;
    }

    if (!inSubsection) {
      if (trimmed == '$subsection:') {
        inSubsection = true;
        subsectionIndent = indent;
      }
      continue;
    }

    if (indent <= subsectionIndent) {
      inSubsection = false;
      if (trimmed == '$subsection:') {
        inSubsection = true;
        subsectionIndent = indent;
      }
      continue;
    }

    final colonIndex = trimmed.indexOf(':');
    if (colonIndex <= 0) continue;
    final key = trimmed.substring(0, colonIndex).trim();
    final value = trimmed.substring(colonIndex + 1).trim();
    result[key] = value;
  }

  return result;
}

void main() {
  final scanner = ArchScanner();
  final rootLines = scanner.readLines('analysis_options.yaml');
  final rootErrors = _parseYamlSectionMap(
    rootLines,
    section: 'analyzer',
    subsection: 'errors',
  );
  final rootRules = _parseYamlSectionMap(
    rootLines,
    section: 'linter',
    subsection: 'rules',
  );

  test('root analysis_options.yaml enables all Tier A lint rules', () {
    expect(rootErrors, isNotEmpty);
    final missing = <String>[
      for (final rule in _tierARules)
        if (rootRules[rule] != 'true') rule,
    ];
    expect(
      missing,
      isEmpty,
      reason: 'Missing Tier A rules in analysis_options.yaml: $missing',
    );
  });

  for (final pkgPath in _packageOptionsPaths) {
    test('$pkgPath matches root analyzer.errors and linter.rules', () {
      final pkgLines = scanner.readLines(pkgPath);
      final pkgErrors = _parseYamlSectionMap(
        pkgLines,
        section: 'analyzer',
        subsection: 'errors',
      );
      final pkgRules = _parseYamlSectionMap(
        pkgLines,
        section: 'linter',
        subsection: 'rules',
      );

      expect(
        pkgErrors,
        equals(rootErrors),
        reason: '$pkgPath analyzer.errors drifted from analysis_options.yaml',
      );

      final drift = <String>[];
      rootRules.forEach((rule, rootValue) {
        if (_flutterOnlyRules.contains(rule) && !pkgRules.containsKey(rule)) {
          return;
        }
        final pkgValue = pkgRules[rule];
        if (pkgValue != rootValue) {
          drift.add('$rule (root=$rootValue, package=$pkgValue)');
        }
      });

      expect(
        drift,
        isEmpty,
        reason:
            '$pkgPath linter.rules drifted from analysis_options.yaml:\n'
            '${drift.join('\n')}',
      );
    });
  }
}
