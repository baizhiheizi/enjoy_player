import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

/// A non-directive comment found in authored Dart source.
final class CommentViolation {
  /// Creates a violation for [relativePath] at 1-based [line].
  const CommentViolation({
    required this.relativePath,
    required this.line,
    required this.snippet,
  });

  final String relativePath;
  final int line;
  final String snippet;

  @override
  String toString() => '$relativePath:$line: $snippet';
}

/// A parsed Dart `import`, `export`, `part`, or `part of` URI reference.
final class DartDirective {
  /// Creates a directive record extracted from a Dart file.
  const DartDirective({
    required this.line,
    required this.kind,
    required this.uri,
    required this.isConditional,
  });

  final int line;
  final String kind;
  final String uri;
  final bool isConditional;
}

/// Cached lexer output for a single Dart source file.
final class LexedDartFile {
  /// Creates a lexer result holding blanked [codeOnly] and [violations].
  const LexedDartFile({required this.codeOnly, required this.violations});

  final String codeOnly;
  final List<CommentViolation> violations;
}

final class _StringFrame {
  const _StringFrame({
    required this.quote,
    required this.isRaw,
    required this.enteredBraceDepth,
  });

  final String quote;
  final bool isRaw;
  final int enteredBraceDepth;
}

/// Cached repository file walker, Dart lexer, and directive parser.
final class ArchScanner {
  /// Creates a scanner rooted at [root], or discovered from current directory.
  ArchScanner({Directory? root}) : root = root ?? _findRepoRoot();

  final Directory root;

  static final RegExp _directiveCommentPattern = RegExp(
    r'^//\s*(?:ignore:|ignore_for_file:|coverage:ignore|'
    r'dart format off\b|dart format on\b)',
  );
  static final RegExp _directiveKeywordPattern = RegExp(
    r'(?:^|[;\n])[ \t]*(import|export|part(?:\s+of)?)(?=\s)',
  );
  static final RegExp _primaryDirectivePattern = RegExp(
    r'^(import|export|part(?:\s+of)?)\s+([\x27\x22])([^\x27\x22]+)\2([\s\S]*)$',
  );
  static final RegExp _conditionalUriPattern = RegExp(
    r'if\s*\([^)]*\)\s*([\x27\x22])([^\x27\x22]+)\1',
  );
  static final RegExp _whitespacePattern = RegExp(r'\s+');

  static const List<String> _authoredPackageRoots = [
    'packages/azure_speech/lib',
    'packages/azure_speech/test',
    'packages/forced_alignment/lib',
    'packages/forced_alignment/test',
  ];

  static const List<String> _authoredPackageLibRoots = [
    'packages/azure_speech/lib',
    'packages/forced_alignment/lib',
  ];

  List<String>? _libFiles;
  List<String>? _allLibFiles;
  List<String>? _testFiles;
  List<String>? _packageAuthoredFiles;
  List<String>? _packageLibFiles;
  final Map<String, String> _textCache = {};
  final Map<String, List<String>> _linesCache = {};
  final Map<String, LexedDartFile> _lexCache = {};
  final Map<String, List<DartDirective>> _directiveCache = {};

  /// Authored non-generated Dart files under `lib/` excluding `lib/l10n/`.
  List<String> get libFiles =>
      _libFiles ??= _walkDart('lib', skipGenerated: true, skipL10n: true);

  /// All Dart files under `lib/`, including generated files and `lib/l10n/`.
  List<String> get allLibFiles =>
      _allLibFiles ??= _walkDart('lib', skipGenerated: false, skipL10n: false);

  /// Authored non-generated Dart files under `test/`.
  List<String> get testFiles =>
      _testFiles ??= _walkDart('test', skipGenerated: true, skipL10n: false);

  /// Authored Dart files under `packages/{azure_speech,forced_alignment}/`.
  List<String> get packageAuthoredFiles => _packageAuthoredFiles ??= [
    for (final dir in _authoredPackageRoots)
      ..._walkDart(dir, skipGenerated: true, skipL10n: false),
  ]..sort();

  /// Authored `lib/` Dart files in `azure_speech` and `forced_alignment`.
  List<String> get packageLibFiles => _packageLibFiles ??= [
    for (final dir in _authoredPackageLibRoots)
      ..._walkDart(dir, skipGenerated: true, skipL10n: false),
  ]..sort();

  /// Reads and caches UTF-8 contents of a repo-relative POSIX path.
  String readText(String relativePath) => _textCache.putIfAbsent(
    relativePath,
    () => File(p.join(root.path, relativePath)).readAsStringSync(),
  );

  /// Splits and caches lines of a repo-relative POSIX path.
  List<String> readLines(String relativePath) => _linesCache.putIfAbsent(
    relativePath,
    () => const LineSplitter().convert(readText(relativePath)),
  );

  /// Returns cached lexer output (blanked code and comment violations).
  LexedDartFile lex(String relativePath) => _lexCache.putIfAbsent(
    relativePath,
    () => _lexDart(relativePath, readText(relativePath)),
  );

  /// Returns non-directive `//` and non-doc `/* */` comments in a file.
  List<CommentViolation> findCommentViolations(String relativePath) =>
      lex(relativePath).violations;

  /// Returns source text with comments and string contents replaced by spaces.
  String codeOnly(String relativePath) => lex(relativePath).codeOnly;

  /// Returns parsed `import`/`export`/`part`/`part of` directives in a file.
  List<DartDirective> directivesOf(String relativePath) =>
      _directiveCache.putIfAbsent(relativePath, () {
        final raw = readText(relativePath);
        final code = codeOnly(relativePath);
        final result = <DartDirective>[];
        for (final match in _directiveKeywordPattern.allMatches(code)) {
          final kw = match.group(1)!;
          final kwStart = match.end - kw.length;
          final semiOffset = code.indexOf(';', kwStart);
          if (semiOffset == -1) continue;
          final slice = raw.substring(kwStart, semiOffset);
          final parsed = _primaryDirectivePattern.firstMatch(slice);
          if (parsed == null) continue;
          final kind = parsed.group(1)!.replaceAll(_whitespacePattern, ' ');
          final line = lineNumberAt(raw, kwStart);
          result.add(
            DartDirective(
              line: line,
              kind: kind,
              uri: parsed.group(3)!,
              isConditional: false,
            ),
          );
          final rest = parsed.group(4) ?? '';
          for (final cond in _conditionalUriPattern.allMatches(rest)) {
            result.add(
              DartDirective(
                line: line,
                kind: kind,
                uri: cond.group(2)!,
                isConditional: true,
              ),
            );
          }
        }
        return result;
      });

  /// Resolves a directive [uri] from [sourceRelativePath] to a repo path.
  ///
  /// Returns `null` for `dart:` libraries and external `package:` imports.
  String? resolveDirectivePath(String sourceRelativePath, String uri) {
    const selfPrefix = 'package:enjoy_player/';
    if (uri.startsWith(selfPrefix)) {
      return p.posix.normalize('lib/${uri.substring(selfPrefix.length)}');
    }
    if (uri.startsWith('dart:') || uri.startsWith('package:')) {
      return null;
    }
    return p.posix.normalize(
      p.posix.join(p.posix.dirname(sourceRelativePath), uri),
    );
  }

  /// Returns whether a repo-relative file exists on disk.
  bool fileExists(String relativePath) =>
      File(p.join(root.path, relativePath)).existsSync();

  /// Converts an absolute or nested path to a repo-relative POSIX path.
  String relativePosix(String filePath) =>
      p.posix.joinAll(p.split(p.relative(filePath, from: root.path)));

  /// Returns the 1-based line number for [offset] within [text].
  static int lineNumberAt(String text, int offset) {
    var line = 1;
    for (var i = 0; i < offset; i++) {
      if (text.codeUnitAt(i) == 0x0A) line++;
    }
    return line;
  }

  List<String> _walkDart(
    String relativeDir, {
    required bool skipGenerated,
    required bool skipL10n,
  }) {
    final directory = Directory(p.join(root.path, relativeDir));
    if (!directory.existsSync()) return const [];
    final paths = <String>[];
    for (final entity in directory.listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final rel = relativePosix(entity.path);
      if (_isSkippedPath(
        rel,
        skipGenerated: skipGenerated,
        skipL10n: skipL10n,
      )) {
        continue;
      }
      paths.add(rel);
    }
    paths.sort();
    return paths;
  }

  static bool _isSkippedPath(
    String rel, {
    required bool skipGenerated,
    required bool skipL10n,
  }) {
    if (rel.contains('/.dart_tool/')) return true;
    if (rel.startsWith('packages/ffmpeg_kit_flutter_new/')) return true;
    if (rel.startsWith('packages/flutter_secure_storage_linux/')) return true;
    if (skipL10n && rel.startsWith('lib/l10n/')) return true;
    if (skipGenerated &&
        (rel.endsWith('.g.dart') || rel.endsWith('.freezed.dart'))) {
      return true;
    }
    return false;
  }

  static Directory _findRepoRoot() {
    var dir = Directory.current;
    while (true) {
      if (Directory(p.join(dir.path, 'lib')).existsSync() &&
          File(p.join(dir.path, 'pubspec.yaml')).existsSync()) {
        return dir;
      }
      final parent = dir.parent;
      if (parent.path == dir.path) {
        throw StateError('could not locate repo root from ${dir.path}');
      }
      dir = parent;
    }
  }

  static LexedDartFile _lexDart(String relativePath, String src) {
    final len = src.length;
    final out = StringBuffer();
    final violations = <CommentViolation>[];
    final strStack = <_StringFrame>[];
    final interpDepths = <int>{};
    var braceDepth = 0;
    var line = 1;
    var i = 0;

    void blankRange(int start, int end) {
      for (var k = start; k < end; k++) {
        out.write(src.codeUnitAt(k) == 0x0A ? '\n' : ' ');
      }
    }

    while (i < len) {
      if (strStack.isNotEmpty &&
          strStack.last.enteredBraceDepth == braceDepth) {
        final frame = strStack.last;
        if (src.startsWith(frame.quote, i)) {
          strStack.removeLast();
          blankRange(i, i + frame.quote.length);
          i += frame.quote.length;
          continue;
        }
        final code = src.codeUnitAt(i);
        if (code == 0x5C && !frame.isRaw) {
          final end = i + 1 < len ? i + 2 : len;
          if (i + 1 < len && src.codeUnitAt(i + 1) == 0x0A) line++;
          blankRange(i, end);
          i = end;
          continue;
        }
        if (code == 0x24 &&
            !frame.isRaw &&
            i + 1 < len &&
            src.codeUnitAt(i + 1) == 0x7B) {
          blankRange(i, i + 2);
          i += 2;
          braceDepth++;
          interpDepths.add(braceDepth);
          continue;
        }
        if (code == 0x0A) line++;
        out.write(code == 0x0A ? '\n' : ' ');
        i++;
        continue;
      }

      final code = src.codeUnitAt(i);
      if (code == 0x2F && i + 1 < len && src.codeUnitAt(i + 1) == 0x2F) {
        final startLine = line;
        final nl = src.indexOf('\n', i);
        final end = nl == -1 ? len : nl;
        final text = src.substring(i, end);
        if (!text.startsWith('///') &&
            !_directiveCommentPattern.hasMatch(text)) {
          violations.add(
            CommentViolation(
              relativePath: relativePath,
              line: startLine,
              snippet: _clipSnippet(text),
            ),
          );
        }
        blankRange(i, end);
        i = end;
        continue;
      }

      if (code == 0x2F && i + 1 < len && src.codeUnitAt(i + 1) == 0x2A) {
        final startLine = line;
        final isDoc =
            i + 2 < len &&
            src.codeUnitAt(i + 2) == 0x2A &&
            (i + 3 >= len || src.codeUnitAt(i + 3) != 0x2F);
        var depth = 1;
        var j = i + 2;
        while (j < len && depth > 0) {
          final inner = src.codeUnitAt(j);
          if (inner == 0x0A) {
            line++;
            j++;
          } else if (inner == 0x2F &&
              j + 1 < len &&
              src.codeUnitAt(j + 1) == 0x2A) {
            depth++;
            j += 2;
          } else if (inner == 0x2A &&
              j + 1 < len &&
              src.codeUnitAt(j + 1) == 0x2F) {
            depth--;
            j += 2;
          } else {
            j++;
          }
        }
        if (!isDoc) {
          final rawBlock = src.substring(i, j);
          final firstNl = rawBlock.indexOf('\n');
          final firstLine = firstNl == -1
              ? rawBlock
              : rawBlock.substring(0, firstNl);
          violations.add(
            CommentViolation(
              relativePath: relativePath,
              line: startLine,
              snippet: _clipSnippet(firstLine),
            ),
          );
        }
        blankRange(i, j);
        i = j;
        continue;
      }

      if (code == 0x72 &&
          i + 1 < len &&
          _isQuote(src.codeUnitAt(i + 1)) &&
          (i == 0 || !_isIdentChar(src.codeUnitAt(i - 1)))) {
        final q = src[i + 1];
        final triple = q * 3;
        final quote = src.startsWith(triple, i + 1) ? triple : q;
        blankRange(i, i + 1 + quote.length);
        i += 1 + quote.length;
        strStack.add(
          _StringFrame(
            quote: quote,
            isRaw: true,
            enteredBraceDepth: braceDepth,
          ),
        );
        continue;
      }

      if (_isQuote(code)) {
        final q = src[i];
        final triple = q * 3;
        final quote = src.startsWith(triple, i) ? triple : q;
        blankRange(i, i + quote.length);
        i += quote.length;
        strStack.add(
          _StringFrame(
            quote: quote,
            isRaw: false,
            enteredBraceDepth: braceDepth,
          ),
        );
        continue;
      }

      if (code == 0x7B) {
        braceDepth++;
        out.write('{');
        i++;
        continue;
      }

      if (code == 0x7D) {
        if (interpDepths.remove(braceDepth)) {
          braceDepth--;
          out.write(' ');
        } else {
          if (braceDepth > 0) braceDepth--;
          out.write('}');
        }
        i++;
        continue;
      }

      if (code == 0x0A) line++;
      out.writeCharCode(code);
      i++;
    }

    return LexedDartFile(codeOnly: out.toString(), violations: violations);
  }

  static bool _isQuote(int codeUnit) => codeUnit == 0x27 || codeUnit == 0x22;

  static bool _isIdentChar(int c) =>
      (c >= 0x30 && c <= 0x39) ||
      (c >= 0x41 && c <= 0x5A) ||
      (c >= 0x61 && c <= 0x7A) ||
      c == 0x5F ||
      c == 0x24;

  static String _clipSnippet(String raw) {
    final trimmed = raw.trim();
    return trimmed.length <= 120 ? trimmed : '${trimmed.substring(0, 120)}...';
  }
}
