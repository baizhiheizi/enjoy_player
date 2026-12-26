import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  test(
    'every relative markdown link and heading anchor resolves in repository',
    () {
      final brokenPaths = <String>[];
      final brokenAnchors = <String>[];
      final anchorCache = <String, Set<String>>{};

      Set<String> anchorsFor(File mdFile) {
        final key = _normalized(p.normalize(mdFile.path));
        return anchorCache.putIfAbsent(
          key,
          () => _headingAnchors(mdFile.readAsStringSync()),
        );
      }

      for (final file in _markdownFiles()) {
        final displayPath = _normalized(file.path);
        final text = file.readAsStringSync();
        for (final target in _localLinkTargets(text)) {
          if (target.startsWith('#')) {
            final anchor = _decodeUriPart(target.substring(1));
            if (anchor.isNotEmpty && !anchorsFor(file).contains(anchor)) {
              brokenAnchors.add('$displayPath -> $target');
            }
            continue;
          }
          final hashIndex = target.indexOf('#');
          final pathPart = hashIndex == -1
              ? target
              : target.substring(0, hashIndex);
          final fragment = hashIndex == -1
              ? ''
              : _decodeUriPart(target.substring(hashIndex + 1));
          final resolved = _resolve(file, pathPart);
          final targetFile = File(resolved);
          final exists =
              targetFile.existsSync() || Directory(resolved).existsSync();
          if (!exists) {
            brokenPaths.add('$displayPath -> $target');
            continue;
          }
          if (fragment.isNotEmpty &&
              resolved.endsWith('.md') &&
              targetFile.existsSync() &&
              !anchorsFor(targetFile).contains(fragment)) {
            brokenAnchors.add('$displayPath -> $target');
          }
        }
      }

      expect(
        brokenPaths,
        isEmpty,
        reason:
            'These relative links point at paths that do not exist in the '
            'repository. Either the target moved or the link is stale:\n'
            '${brokenPaths.join('\n')}\n'
            'Archived OpenSpec changes are not scanned: they are frozen '
            'records of a design as it was archived, so their links may name '
            'paths that have since moved.',
      );
      expect(
        brokenAnchors,
        isEmpty,
        reason:
            'These markdown links point at missing heading anchors:\n'
            '${brokenAnchors.join('\n')}',
      );
    },
  );
}

List<File> _markdownFiles() {
  final files = <File>[File('README.md'), File('AGENTS.md')];
  for (final root in const ['docs', 'openspec']) {
    final directory = Directory(root);
    if (!directory.existsSync()) {
      continue;
    }
    for (final entity in directory.listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.md')) {
        continue;
      }
      if (_normalized(entity.path).startsWith(_archivePrefix)) {
        continue;
      }
      files.add(entity);
    }
  }
  files.sort((a, b) => a.path.compareTo(b.path));
  return files;
}

const _archivePrefix = 'openspec/changes/archive/';

final RegExp _fencePattern = RegExp(r'^\s{0,3}(`{3,}|~{3,})');
final RegExp _headingPattern = RegExp(r'^\s{0,3}#{1,6}\s+(.*?)\s*$');
final RegExp _inlineCodePattern = RegExp(r'`[^`\n]*`');
final RegExp _linkPattern = RegExp(r'\[([^\]\n]*)\]\(([^)\s]+)\)');
final RegExp _imagePattern = RegExp(r'!\[([^\]]*)\]\([^)]*\)');
final RegExp _htmlTagPattern = RegExp(r'<[^>]+>');
final RegExp _trailingHashesPattern = RegExp(r'\s+#+\s*$');
final RegExp _slugStripPattern = RegExp(r'[^\p{L}\p{N}\-_ ]', unicode: true);

String _normalized(String path) => path.replaceAll(r'\', '/');

Iterable<String> _localLinkTargets(String text) sync* {
  final withoutFences = _stripFencedBlocks(text);
  final withoutCode = withoutFences.replaceAll(_inlineCodePattern, '');
  for (final match in _linkPattern.allMatches(withoutCode)) {
    final target = match.group(2)!;
    if (target.contains('://') || target.startsWith('mailto:')) {
      continue;
    }
    yield target;
  }
}

String _stripFencedBlocks(String text) {
  final buffer = StringBuffer();
  String? fenceChar;
  var fenceLength = 0;

  for (final line in text.split('\n')) {
    final match = _fencePattern.firstMatch(line);
    if (match != null) {
      final marker = match.group(1)!;
      if (fenceChar == null) {
        fenceChar = marker[0];
        fenceLength = marker.length;
        continue;
      }
      final trimmed = line.trim();
      if (marker[0] == fenceChar &&
          trimmed.length >= fenceLength &&
          trimmed == fenceChar * trimmed.length) {
        fenceChar = null;
        fenceLength = 0;
        continue;
      }
    }
    if (fenceChar == null) {
      buffer.writeln(line);
    }
  }
  return buffer.toString();
}

Set<String> _headingAnchors(String text) {
  final anchors = <String>{};
  final counts = <String, int>{};
  final withoutFences = _stripFencedBlocks(text);

  for (final line in withoutFences.split('\n')) {
    final match = _headingPattern.firstMatch(line);
    if (match == null) continue;
    final slug = _githubSlug(match.group(1)!);
    if (slug.isEmpty) continue;
    final seen = counts[slug] ?? 0;
    counts[slug] = seen + 1;
    anchors.add(seen == 0 ? slug : '$slug-$seen');
  }
  return anchors;
}

String _githubSlug(String heading) {
  final stripped = _stripInlineMarkdown(heading).toLowerCase();
  return stripped.replaceAll(_slugStripPattern, '').replaceAll(' ', '-');
}

String _stripInlineMarkdown(String heading) => heading
    .replaceAllMapped(_imagePattern, (m) => m.group(1) ?? '')
    .replaceAllMapped(_linkPattern, (m) => m.group(1) ?? '')
    .replaceAll('`', '')
    .replaceAll(_htmlTagPattern, '')
    .replaceAll('**', '')
    .replaceAll('__', '')
    .replaceAll('*', '')
    .replaceAll(_trailingHashesPattern, '')
    .trim();

String _decodeUriPart(String raw) {
  try {
    return Uri.decodeComponent(raw);
  } on ArgumentError {
    return raw;
  }
}

String _resolve(File file, String pathPart) {
  final decoded = _decodeUriPart(pathPart);
  return p.normalize(p.join(p.dirname(file.path), decoded));
}
