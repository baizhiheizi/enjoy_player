/// Native SubStation Alpha (`.ass` / `.ssa`) subtitle parser.
library;

import 'package:enjoy_player/domain/transcript_line.dart';

/// Parsed dialogue row from an `[Events]` section before merging or splitting.
class AssDialogueEvent {
  const AssDialogueEvent({
    required this.layer,
    required this.startMs,
    required this.endMs,
    required this.style,
    required this.name,
    required this.text,
  });

  final int layer;
  final int startMs;
  final int endMs;
  final String style;
  final String name;
  final String text;

  int get durationMs => endMs - startMs;

  TranscriptLine toTranscriptLine() =>
      TranscriptLine(text: text, startMs: startMs, durationMs: endMs - startMs);
}

/// Parses `.ass` and `.ssa` scripts using the `[Events]` `Format:` header.
class AssParser {
  const AssParser();

  static const _defaultColumns = <String>[
    'layer',
    'start',
    'end',
    'style',
    'name',
    'marginl',
    'marginr',
    'marginv',
    'effect',
    'text',
  ];

  static final RegExp _sectionHeaderRegExp = RegExp(r'^\s*\[([^\]]+)\]\s*$');
  static final RegExp _overrideBlockRegExp = RegExp(r'\{[^}]*\}');
  static final RegExp _drawingTagRegExp = RegExp(r'\\p([0-9]+)');
  static final RegExp _assLineBreakRegExp = RegExp(r'\\[Nn]');
  static final RegExp _assHardSpaceRegExp = RegExp(r'\\h');
  static final RegExp _horizontalSpacesRegExp = RegExp(r'[ \t]{2,}');
  static final RegExp _timestampRegExp = RegExp(
    r'^(\d+):(\d{1,2}):(\d{1,2})[.:](\d{1,3})$',
  );

  List<TranscriptLine> parse(String content) => [
    for (final event in parseEvents(content)) event.toTranscriptLine(),
  ];

  /// Extracts dialogue rows sorted by `(startMs, endMs, layer, sourceOrder)`.
  List<AssDialogueEvent> parseEvents(String content) {
    final normalized = _normalizeContent(content);
    if (normalized.isEmpty) return const [];

    final lines = normalized.split('\n');
    var inEvents = false;
    var columnIndex = _indexColumns(_defaultColumns);
    var columnCount = _defaultColumns.length;
    final indexed = <({AssDialogueEvent event, int order})>[];
    var order = 0;

    for (final rawLine in lines) {
      final line = rawLine.trimLeft();
      if (line.isEmpty || line.startsWith(';')) continue;

      final sectionMatch = _sectionHeaderRegExp.firstMatch(line);
      if (sectionMatch != null) {
        final section = sectionMatch.group(1)!.trim().toLowerCase();
        inEvents = section == 'events';
        continue;
      }
      if (!inEvents) continue;

      final colon = line.indexOf(':');
      if (colon <= 0) continue;
      final descriptor = line.substring(0, colon).trim().toLowerCase();
      final payload = line.substring(colon + 1);

      if (descriptor == 'format') {
        final columns = payload
            .split(',')
            .map((part) => part.trim().toLowerCase())
            .toList();
        if (columns.isNotEmpty) {
          columnIndex = _indexColumns(columns);
          columnCount = columns.length;
        }
        continue;
      }

      if (descriptor != 'dialogue') continue;

      final fields = _splitDialogueFields(payload, columnCount);
      final startIdx = columnIndex['start'];
      final endIdx = columnIndex['end'];
      final textIdx = columnIndex['text'];
      if (startIdx == null || endIdx == null || textIdx == null) continue;
      if (startIdx >= fields.length ||
          endIdx >= fields.length ||
          textIdx >= fields.length) {
        continue;
      }

      final startMs = _parseTimestampMs(fields[startIdx]);
      final endMs = _parseTimestampMs(fields[endIdx]);
      if (startMs == null || endMs == null || endMs <= startMs) continue;

      final cleanText = cleanDialogueText(fields[textIdx]);
      if (cleanText.isEmpty) continue;

      final layerIdx = columnIndex['layer'] ?? columnIndex['marked'];
      final styleIdx = columnIndex['style'];
      final nameIdx = columnIndex['name'];
      final layer = layerIdx != null && layerIdx < fields.length
          ? _parseLayer(fields[layerIdx])
          : 0;
      final style = styleIdx != null && styleIdx < fields.length
          ? fields[styleIdx].trim()
          : '';
      final name = nameIdx != null && nameIdx < fields.length
          ? fields[nameIdx].trim()
          : '';

      indexed.add((
        event: AssDialogueEvent(
          layer: layer,
          startMs: startMs,
          endMs: endMs,
          style: style,
          name: name,
          text: cleanText,
        ),
        order: order++,
      ));
    }

    indexed.sort((a, b) {
      final startCmp = a.event.startMs.compareTo(b.event.startMs);
      if (startCmp != 0) return startCmp;
      final endCmp = a.event.endMs.compareTo(b.event.endMs);
      if (endCmp != 0) return endCmp;
      final layerCmp = a.event.layer.compareTo(b.event.layer);
      if (layerCmp != 0) return layerCmp;
      return a.order.compareTo(b.order);
    });

    return [for (final item in indexed) item.event];
  }

  /// Strips override tags and vector drawing commands, converts `\N`/`\n` to
  /// line breaks, and turns `\h` into spaces.
  static String cleanDialogueText(String raw) {
    final withoutDrawings = _stripVectorDrawingBlocks(raw);
    final withoutOverrides = withoutDrawings.replaceAll(
      _overrideBlockRegExp,
      '',
    );
    final withBreaks = withoutOverrides
        .replaceAll(_assLineBreakRegExp, '\n')
        .replaceAll(_assHardSpaceRegExp, ' ');
    final keptLines = <String>[];
    for (final line in withBreaks.split('\n')) {
      final trimmed = line.replaceAll(_horizontalSpacesRegExp, ' ').trim();
      if (trimmed.isNotEmpty) keptLines.add(trimmed);
    }
    return keptLines.join('\n');
  }

  static String _stripVectorDrawingBlocks(String input) {
    if (!input.contains(r'\p')) return input;
    final out = StringBuffer();
    var drawing = false;
    var cursor = 0;

    for (final match in _overrideBlockRegExp.allMatches(input)) {
      if (!drawing) {
        out.write(input.substring(cursor, match.start));
      }
      final block = match.group(0)!;
      for (final tag in _drawingTagRegExp.allMatches(block)) {
        final mode = int.tryParse(tag.group(1)!) ?? 0;
        drawing = mode > 0;
      }
      cursor = match.end;
    }

    if (!drawing) {
      out.write(input.substring(cursor));
    }
    return out.toString();
  }

  static Map<String, int> _indexColumns(List<String> columns) {
    final index = <String, int>{};
    for (var i = 0; i < columns.length; i++) {
      final name = columns[i];
      if (name.isNotEmpty && !index.containsKey(name)) {
        index[name] = i;
      }
    }
    return index;
  }

  static List<String> _splitDialogueFields(String payload, int columnCount) {
    if (columnCount <= 1) return [payload];
    final fields = <String>[];
    var start = 0;
    for (var i = 0; i < columnCount - 1; i++) {
      final comma = payload.indexOf(',', start);
      if (comma < 0) {
        fields.add(payload.substring(start));
        return fields;
      }
      fields.add(payload.substring(start, comma));
      start = comma + 1;
    }
    fields.add(payload.substring(start));
    return fields;
  }

  static int _parseLayer(String raw) {
    final trimmed = raw.trim();
    final direct = int.tryParse(trimmed);
    if (direct != null) return direct;
    final match = RegExp(r'(\d+)').firstMatch(trimmed);
    return match != null ? (int.tryParse(match.group(1)!) ?? 0) : 0;
  }

  static int? _parseTimestampMs(String raw) {
    final match = _timestampRegExp.firstMatch(raw.trim());
    if (match == null) return null;
    final hours = int.tryParse(match.group(1)!);
    final minutes = int.tryParse(match.group(2)!);
    final seconds = int.tryParse(match.group(3)!);
    final fraction = match.group(4)!;
    if (hours == null || minutes == null || seconds == null) return null;
    if (minutes > 59 || seconds > 59) return null;
    final millis = switch (fraction.length) {
      1 => int.parse(fraction) * 100,
      2 => int.parse(fraction) * 10,
      _ => int.parse(fraction.substring(0, 3)),
    };
    return hours * 3600000 + minutes * 60000 + seconds * 1000 + millis;
  }

  static String _normalizeContent(String content) {
    final stripped = content.startsWith('\uFEFF')
        ? content.substring(1)
        : content;
    if (!stripped.contains('\r')) return stripped;
    return stripped.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  }
}
