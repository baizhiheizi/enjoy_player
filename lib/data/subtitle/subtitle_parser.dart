/// Strategy interface + dispatcher for subtitle formats.
library;

import 'dart:isolate';

import 'package:enjoy_player/domain/subtitle/ass_parser.dart';

import 'package:enjoy_player/domain/subtitle/subtitle_markup_parser.dart'
    show tagStripRegExp;
import 'package:enjoy_player/domain/transcript_line.dart';

export 'package:enjoy_player/domain/subtitle/ass_parser.dart';

const int kParseSubtitleComputeBytes = 16 * 1024;

/// Splits [content] into lines, normalizing CRLF and lone CR separators.
List<String> _splitLines(String content) {
  if (!content.contains('\r')) return content.split('\n');
  final lines = content.split('\n');
  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];
    final carriageReturn = line.indexOf('\r');
    if (carriageReturn < 0) continue;
    if (carriageReturn != line.length - 1) return _splitLegacyLines(content);
    final stripped = line.substring(0, carriageReturn);
    if (stripped.contains('\r')) return _splitLegacyLines(content);
    lines[i] = stripped;
  }
  return lines;
}

List<String> _splitLegacyLines(String content) =>
    content.replaceAll('\r\n', '\n').replaceAll('\r', '\n').split('\n');

/// True when [line] is empty or contains only whitespace.
bool _isBlank(String line) {
  for (var i = 0; i < line.length; i++) {
    final unit = line.codeUnitAt(i);
    if (unit > 0x7F) return line.trim().isEmpty;
    if (unit > 0x20) return false;
  }
  return true;
}

/// True when trimmed [line] is non-empty and holds only ASCII digits.
bool _isTrimmedAllDigits(String line) {
  var start = 0;
  var end = line.length;
  while (start < end && line.codeUnitAt(start) <= 0x20) {
    start++;
  }
  while (end > start && line.codeUnitAt(end - 1) <= 0x20) {
    end--;
  }
  if (start == end) return false;
  if (line.codeUnitAt(start) > 0x7F || line.codeUnitAt(end - 1) > 0x7F) {
    return _isAllDigits(line.trim());
  }
  for (var i = start; i < end; i++) {
    final unit = line.codeUnitAt(i);
    if (unit < 48 || unit > 57) return false;
  }
  return true;
}

/// True when [line] is non-empty and holds only ASCII digits.
bool _isAllDigits(String line) {
  if (line.isEmpty) return false;
  for (var i = 0; i < line.length; i++) {
    final unit = line.codeUnitAt(i);
    if (unit < 48 || unit > 57) return false;
  }
  return true;
}

bool _isDigit(int unit) => unit >= 48 && unit <= 57;

/// Reads the digits of `source[start, end)` as a decimal integer.
int _digitsToInt(String source, int start, int end) {
  var value = 0;
  for (var i = start; i < end; i++) {
    value = value * 10 + (source.codeUnitAt(i) - 48);
  }
  return value;
}

int? _tryParseSrtTsSpan(String s, int start, int end) {
  final len = end - start;
  if (len != 11 && len != 12) return null;
  final sep = len == 12 ? start + 8 : start + 7;
  final c1 = len == 12 ? start + 2 : start + 1;
  final c2 = c1 + 3;
  if (s.codeUnitAt(c1) != 0x3A || s.codeUnitAt(c2) != 0x3A) return null;
  final sepUnit = s.codeUnitAt(sep);
  if (sepUnit != 0x2C && sepUnit != 0x2E) return null;
  for (var i = start; i < end; i++) {
    if (i == c1 || i == c2 || i == sep) continue;
    if (!_isDigit(s.codeUnitAt(i))) return null;
  }
  final hours = _digitsToInt(s, start, c1);
  final minutes = _digitsToInt(s, c1 + 1, c2);
  final seconds = _digitsToInt(s, c2 + 1, sep);
  final millis = _digitsToInt(s, sep + 1, end);
  if (minutes > 59 || seconds > 59) return 0;
  return hours * 3600000 + minutes * 60000 + seconds * 1000 + millis;
}

({int start, int end})? _tryParseSrtArrowFast(String line) {
  final arrow = line.indexOf('-->');
  if (arrow < 0) return null;
  var leftEnd = arrow;
  while (leftEnd > 0 && line.codeUnitAt(leftEnd - 1) <= 0x20) {
    leftEnd--;
  }
  var leftStart = 0;
  while (leftStart < leftEnd && line.codeUnitAt(leftStart) <= 0x20) {
    leftStart++;
  }
  final startMs = _tryParseSrtTsSpan(line, leftStart, leftEnd);
  if (startMs == null) return null;

  var rightStart = arrow + 3;
  while (rightStart < line.length && line.codeUnitAt(rightStart) <= 0x20) {
    rightStart++;
  }
  var rightEnd = rightStart;
  while (rightEnd < line.length && line.codeUnitAt(rightEnd) > 0x20) {
    rightEnd++;
  }
  final endMs = _tryParseSrtTsSpan(line, rightStart, rightEnd);
  if (endMs == null) return null;
  return (start: startMs, end: endMs);
}

/// Matches an SRT timestamp arrow line (HH:MM:SS,mmm --> HH:MM:SS,mmm).
final RegExp _kSrtArrow = RegExp(
  r'(\d{1,2}:\d{2}:\d{2}[,.]\d{3})\s*-->\s*(\d{1,2}:\d{2}:\d{2}[,.]\d{3})',
);

/// Matches a VTT timestamp arrow line (with optional hours, MM:SS.mmm).
final RegExp _kVttArrow = RegExp(
  r'(\d{1,2}:)?(\d{2}):(\d{2})\.(\d{3})\s*-->\s*'
  r'(\d{1,2}:)?(\d{2}):(\d{2})\.(\d{3})',
);

/// Routes by filename extension or content sniffing.
class SubtitleParserFacade {
  const SubtitleParserFacade();

  static const SrtParser srt = SrtParser();
  static const VttParser vtt = VttParser();
  static const AssParser ass = AssParser();

  static final RegExp _assTagRegExp = RegExp(r'\{[^}]*\}');
  static final RegExp _assContentSniffRegExp = RegExp(
    r'^\s*(?:\[script info\]|\[v4\+? styles\]|\[events\])',
    caseSensitive: false,
    multiLine: true,
  );

  /// Strips ASS/SSA override tags like {\an8}, {\pos(...)}, {\c&H...&}, etc.
  static String stripAssTags(String text) => text.contains('{')
      ? text.replaceAll(_assTagRegExp, '').trim()
      : text.trim();

  static List<TranscriptLine> _parseWithHintArg(
    ({String content, String? fileName}) arg,
  ) => const SubtitleParserFacade().parseWithHint(
    arg.content,
    fileName: arg.fileName,
  );

  Future<List<TranscriptLine>> parseWithHintGated(
    String content, {
    String? fileName,
  }) {
    if (content.length <= kParseSubtitleComputeBytes) {
      return Future.value(parseWithHint(content, fileName: fileName));
    }
    return Isolate.run(
      () => _parseWithHintArg((content: content, fileName: fileName)),
      debugName: 'subtitle-parse',
    );
  }

  static List<AssDialogueEvent> _parseAssEventsArg(String content) =>
      ass.parseEvents(content);

  /// [AssParser.parseEvents] moved off the UI isolate once [content] exceeds
  /// [kParseSubtitleComputeBytes]. Bilingual splitting needs the
  /// layer-ordered [AssDialogueEvent]s, so the ASS branch cannot route
  /// through [parseWithHintGated].
  static Future<List<AssDialogueEvent>> parseAssEventsGated(String content) {
    if (content.length <= kParseSubtitleComputeBytes) {
      return Future.value(ass.parseEvents(content));
    }
    return Isolate.run(
      () => _parseAssEventsArg(content),
      debugName: 'ass-parse',
    );
  }

  List<TranscriptLine> parseWithHint(String content, {String? fileName}) {
    final lower = fileName?.toLowerCase() ?? '';
    if (lower.endsWith('.ass') || lower.endsWith('.ssa')) {
      return ass.parse(content);
    }
    if (lower.endsWith('.vtt')) return vtt.parse(content);
    if (lower.endsWith('.srt')) return srt.parse(content);
    final trimmed = content.trimLeft();
    if (trimmed.startsWith('WEBVTT')) return vtt.parse(content);
    if (_looksLikeAss(trimmed)) return ass.parse(content);
    return srt.parse(content);
  }

  static bool _looksLikeAss(String trimmed) {
    final head = trimmed.length > 2048 ? trimmed.substring(0, 2048) : trimmed;
    if (!_assContentSniffRegExp.hasMatch(head)) return false;
    return head.contains(
          RegExp(r'^\s*dialogue\s*:', caseSensitive: false, multiLine: true),
        ) ||
        head.contains(
          RegExp(r'^\s*\[script info\]', caseSensitive: false, multiLine: true),
        ) ||
        head.contains(
          RegExp(
            r'^\s*\[v4\+? styles\]',
            caseSensitive: false,
            multiLine: true,
          ),
        );
  }

  List<TranscriptLine> parse(String content) =>
      parseWithHint(content, fileName: null);
}

/// Minimal SRT parser (supports multi-line cues and CRLF).
class SrtParser {
  const SrtParser();

  List<TranscriptLine> parse(String content) {
    final lines = _splitLines(content);
    final cues = <TranscriptLine>[];
    var i = 0;
    var sorted = true;
    var lastStartMs = -1;

    while (i < lines.length) {
      while (i < lines.length && _isBlank(lines[i])) {
        i++;
      }
      if (i >= lines.length) break;

      if (_isTrimmedAllDigits(lines[i])) {
        i++;
      }
      if (i >= lines.length) break;

      final timeLine = lines[i];
      var parsed = _tryParseSrtArrowFast(timeLine);
      if (parsed == null) {
        if (!timeLine.contains('-->')) {
          i++;
          continue;
        }
        final arrowMatch = _kSrtArrow.firstMatch(timeLine);
        if (arrowMatch == null) {
          i++;
          continue;
        }
        parsed = (
          start: _parseTs(arrowMatch.group(1)!),
          end: _parseTs(arrowMatch.group(2)!),
        );
      }
      final start = parsed.start;
      final end = parsed.end;
      i++;

      String text;
      if (i >= lines.length || _isBlank(lines[i])) {
        text = '';
      } else {
        final firstLine = lines[i];
        i++;
        if (i >= lines.length || _isBlank(lines[i])) {
          text = firstLine.trim();
        } else {
          final textBuf = StringBuffer(firstLine);
          while (i < lines.length && !_isBlank(lines[i])) {
            textBuf.writeln();
            textBuf.write(lines[i]);
            i++;
          }
          text = textBuf.toString().trim();
        }
      }

      if (text.isNotEmpty && end > start) {
        if (start < lastStartMs) sorted = false;
        lastStartMs = start;
        cues.add(
          TranscriptLine(text: text, startMs: start, durationMs: end - start),
        );
      }
    }
    if (!sorted) {
      cues.sort((a, b) => a.startMs.compareTo(b.startMs));
    }
    return cues;
  }

  static int _parseTs(String raw) {
    final firstColon = raw.indexOf(':');
    final secondColon = raw.indexOf(':', firstColon + 1);
    final hours = _digitsToInt(raw, 0, firstColon);
    final minutes = _digitsToInt(raw, firstColon + 1, secondColon);
    final seconds = _digitsToInt(raw, secondColon + 1, secondColon + 3);
    final millis = _digitsToInt(raw, secondColon + 4, raw.length);
    if (minutes > 59 || seconds > 59) return 0;
    return hours * 3600000 + minutes * 60000 + seconds * 1000 + millis;
  }
}

/// Minimal WebVTT cue parser (skips headers and NOTE regions).
class VttParser {
  const VttParser();

  List<TranscriptLine> parse(String content) {
    final trimmed = content.startsWith('\uFEFF')
        ? content.substring(1)
        : content;
    final lines = _splitLines(trimmed);
    var i = 0;
    if (lines.isNotEmpty && lines[0].startsWith('WEBVTT')) {
      i = 1;
      while (i < lines.length && !_isBlank(lines[i])) {
        i++;
      }
      while (i < lines.length && _isBlank(lines[i])) {
        i++;
      }
    }

    final cues = <TranscriptLine>[];
    var sorted = true;
    var lastStartMs = -1;

    while (i < lines.length) {
      while (i < lines.length && _isBlank(lines[i])) {
        i++;
      }
      if (i >= lines.length) break;

      var line = lines[i];
      if (line.startsWith('NOTE') ||
          line.startsWith('STYLE') ||
          line.startsWith('REGION')) {
        i++;
        while (i < lines.length && !_isBlank(lines[i])) {
          i++;
        }
        continue;
      }

      if (!line.contains('-->')) {
        i++;
        if (i >= lines.length) break;
        line = lines[i];
      }

      final arrowMatch = _kVttArrow.firstMatch(line);
      if (arrowMatch == null) {
        i++;
        continue;
      }

      final start = _parseVttTs(
        arrowMatch.group(1),
        arrowMatch.group(2)!,
        arrowMatch.group(3)!,
        arrowMatch.group(4)!,
      );
      final end = _parseVttTs(
        arrowMatch.group(5),
        arrowMatch.group(6)!,
        arrowMatch.group(7)!,
        arrowMatch.group(8)!,
      );

      i++;
      final textBuf = StringBuffer();
      while (i < lines.length && !_isBlank(lines[i])) {
        if (textBuf.isNotEmpty) textBuf.writeln();
        textBuf.write(_stripTags(lines[i]));
        i++;
      }
      final cueText = textBuf.toString().trim();
      if (cueText.isNotEmpty && end > start) {
        if (start < lastStartMs) sorted = false;
        lastStartMs = start;
        cues.add(
          TranscriptLine(
            text: cueText,
            startMs: start,
            durationMs: end - start,
          ),
        );
      }
    }
    if (!sorted) {
      cues.sort((a, b) => a.startMs.compareTo(b.startMs));
    }
    return cues;
  }

  static String _stripTags(String l) =>
      l.contains('<') ? l.replaceAll(tagStripRegExp, '').trim() : l.trim();

  static int _parseVttTs(String? hOpt, String mm, String ss, String ms) {
    final hours = hOpt != null ? _digitsToInt(hOpt, 0, hOpt.length - 1) : 0;
    final minutes = _digitsToInt(mm, 0, mm.length);
    final seconds = _digitsToInt(ss, 0, ss.length);
    if (minutes > 59 || seconds > 59) return 0;
    final millis = _digitsToInt(ms, 0, ms.length);
    return hours * 3600000 + minutes * 60000 + seconds * 1000 + millis;
  }
}
