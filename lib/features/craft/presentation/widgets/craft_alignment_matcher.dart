part of 'craft_entry_ipa.dart';

final class _AlignmentItem {
  const _AlignmentItem({
    required this.normWord,
    this.startMs,
    this.durationMs,
    this.phones,
  });

  final String normWord;
  final int? startMs;
  final int? durationMs;
  final List<String>? phones;
}

List<_AlignmentItem>? _parseAlignmentItems(String raw) {
  try {
    final decoded = jsonDecode(raw);
    if (decoded is! List) return null;
    final items = <_AlignmentItem>[];
    for (final entry in decoded) {
      final item = castJsonObjectOrNull(entry);
      if (item == null) continue;
      final word = (item['word'] ?? '').toString().trim();
      final norm = normalizeCraftWord(word);
      if (norm.isEmpty) continue;
      final rawPhones = item['phones'];
      List<String>? phoneLabels;
      if (rawPhones is List) {
        final parsed = [
          for (final p in rawPhones)
            if (p != null && p.toString().trim().isNotEmpty)
              p.toString().trim(),
        ];
        if (parsed.isNotEmpty) phoneLabels = parsed;
      }
      final startMs = item['startMs'] is num
          ? (item['startMs'] as num).toInt()
          : null;
      final endMs = item['endMs'] is num
          ? (item['endMs'] as num).toInt()
          : null;
      final durationMs = (startMs != null && endMs != null && endMs >= startMs)
          ? endMs - startMs
          : null;
      items.add(
        _AlignmentItem(
          normWord: norm,
          startMs: startMs,
          durationMs: durationMs,
          phones: phoneLabels,
        ),
      );
    }
    return items.isEmpty ? null : items;
  } on FormatException {
    return null;
  }
}

Future<List<_AlignmentItem>?> _parseAlignmentItemsGated(String raw) async {
  try {
    return await decodeJsonGated(raw, decode: _parseAlignmentItems)
        as List<_AlignmentItem>?;
  } on FormatException {
    return null;
  }
}

List<_AlignmentItem?>? _matchAlignmentToSurface(
  List<String> tokens,
  List<_AlignmentItem> items,
) {
  final matched = List<_AlignmentItem?>.filled(tokens.length, null);
  var cursor = 0;
  for (var i = 0; i < tokens.length; i++) {
    final norm = normalizeCraftWord(tokens[i]);
    if (norm.isEmpty) continue;
    if (cursor >= items.length) return null;
    if (items[cursor].normWord == norm) {
      matched[i] = items[cursor];
      cursor++;
      continue;
    }
    var acc = '';
    var j = cursor;
    final combinedPhones = <String>[];
    var hasAnyPhones = false;
    final groupStartMs = items[cursor].startMs;
    int? groupEndMs;
    while (j < items.length) {
      acc += items[j].normWord;
      final p = items[j].phones;
      if (p != null && p.isNotEmpty) {
        combinedPhones.addAll(p);
        hasAnyPhones = true;
      }
      final s = items[j].startMs;
      final d = items[j].durationMs;
      if (s != null && d != null) {
        groupEndMs = s + d;
      }
      j++;
      if (acc == norm) {
        final durationMs = (groupStartMs != null && groupEndMs != null)
            ? math.max(0, groupEndMs - groupStartMs)
            : null;
        matched[i] = _AlignmentItem(
          normWord: norm,
          startMs: groupStartMs,
          durationMs: durationMs,
          phones: hasAnyPhones ? combinedPhones : null,
        );
        cursor = j;
        break;
      }
      if (!norm.startsWith(acc)) return null;
    }
    if (matched[i] == null) return null;
  }
  return cursor == items.length ? matched : null;
}

List<_AlignmentItem?> _matchAlignmentLoose(
  List<String> tokens,
  List<_AlignmentItem> items,
) {
  final matched = List<_AlignmentItem?>.filled(tokens.length, null);
  var cursor = 0;
  for (var i = 0; i < tokens.length && cursor < items.length; i++) {
    final norm = normalizeCraftWord(tokens[i]);
    if (norm.isEmpty) continue;
    final limit = math.min(items.length - 1, cursor + 3);
    for (var j = cursor; j <= limit; j++) {
      if (items[j].normWord == norm) {
        matched[i] = items[j];
        cursor = j + 1;
        break;
      }
    }
  }
  return matched;
}
