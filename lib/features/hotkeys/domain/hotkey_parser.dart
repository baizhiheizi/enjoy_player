/// Pure-Dart parser and conflict detector for web-style hotkey strings.
library;

import 'package:meta/meta.dart';

import 'package:enjoy_player/core/cache/lru_store.dart';

final L1Store<String, ParsedHotkey> _parsedHotkeyMemo =
    L1Store<String, ParsedHotkey>(capacity: 128);

@visibleForTesting
int debugHotkeyParseCount = 0;

@visibleForTesting
void resetParseHotkeyMemoForTest() {
  _parsedHotkeyMemo.clear();
  debugHotkeyParseCount = 0;
}

/// Parsed modifiers + main key token (lowercase name or single-char punctuation).
@immutable
class ParsedHotkey {
  const ParsedHotkey({
    required this.ctrl,
    required this.shift,
    required this.alt,
    required this.meta,
    required this.mainToken,
  });

  final bool ctrl;
  final bool shift;
  final bool alt;
  final bool meta;

  /// Lowercase named key (`a`, `space`, `comma`, `[`, etc.).
  final String mainToken;

  /// Canonical string for conflict detection (modifier order: alt, ctrl, meta, shift).
  String get canonical {
    final mods = <String>[
      if (alt) 'alt',
      if (ctrl) 'ctrl',
      if (meta) 'meta',
      if (shift) 'shift',
    ];
    if (mods.isEmpty) return mainToken;
    return '${mods.join('+')}+$mainToken';
  }
}

ParsedHotkey parseHotkeyString(String binding) {
  final cached = _parsedHotkeyMemo.peek(binding);
  if (cached != null) return cached;
  final parsed = parseHotkeyStringUncached(binding);
  _parsedHotkeyMemo.put(binding, parsed);
  return parsed;
}

@visibleForTesting
ParsedHotkey parseHotkeyStringUncached(String binding) {
  debugHotkeyParseCount++;
  final raw = binding.trim();
  if (raw.isEmpty) {
    throw const FormatException('Empty hotkey binding');
  }
  final parts = raw
      .split('+')
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toList();
  if (parts.isEmpty) {
    throw FormatException('Invalid hotkey binding: $binding');
  }

  var ctrl = false;
  var shift = false;
  var alt = false;
  var meta = false;

  var i = 0;
  loop:
  while (i < parts.length - 1) {
    switch (parts[i].toLowerCase()) {
      case 'ctrl':
      case 'control':
        ctrl = true;
      case 'shift':
        shift = true;
      case 'alt':
        alt = true;
      case 'meta':
      case 'cmd':
        meta = true;
      default:
        break loop;
    }
    i++;
  }

  var mainRaw = parts.sublist(i).join('+');
  if (mainRaw.isEmpty) {
    throw FormatException('Invalid hotkey binding: $binding');
  }

  if (mainRaw == '{') {
    shift = true;
    mainRaw = '[';
  } else if (mainRaw == '}') {
    shift = true;
    mainRaw = ']';
  }

  final mainToken = _normalizeMainToken(mainRaw);
  return ParsedHotkey(
    ctrl: ctrl,
    shift: shift,
    alt: alt,
    meta: meta,
    mainToken: mainToken,
  );
}

String _normalizeMainToken(String raw) {
  final t = raw.trim();
  if (t.length == 1) {
    final c = t.codeUnitAt(0);
    if ((c >= 0x41 && c <= 0x5a) || (c >= 0x61 && c <= 0x7a)) {
      return t.toLowerCase();
    }
    return t;
  }
  return t.toLowerCase();
}

/// Whether [candidate] conflicts with [existing] (same canonical chord).
bool hotkeyBindingsConflict(String candidate, String existing) {
  try {
    return parseHotkeyString(candidate).canonical ==
        parseHotkeyString(existing).canonical;
  } on FormatException {
    return false;
  }
}
