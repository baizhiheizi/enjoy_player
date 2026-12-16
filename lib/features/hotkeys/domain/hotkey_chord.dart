/// Parse web-style hotkey strings and match [KeyDownEvent] (Flutter desktop).
library;

import 'package:enjoy_player/core/cache/lru_store.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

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
  ParsedHotkey({
    required this.ctrl,
    required this.shift,
    required this.alt,
    required this.meta,
    required this.mainToken,
  }) : targetKey = _logicalKeyForMainToken(mainToken);

  final bool ctrl;
  final bool shift;
  final bool alt;
  final bool meta;

  /// Lowercase named key (`a`, `space`, `comma`, `[`, etc.).
  final String mainToken;

  /// Pre-resolved [LogicalKeyboardKey] for [mainToken], or null if unknown.
  final LogicalKeyboardKey? targetKey;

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

final class HotkeyEventSnapshot {
  HotkeyEventSnapshot.fromEvent(KeyDownEvent event)
    : baseKey = hotkeyBaseKey(event),
      ctrl = HardwareKeyboard.instance.isControlPressed,
      shift = HardwareKeyboard.instance.isShiftPressed,
      alt = HardwareKeyboard.instance.isAltPressed,
      meta = HardwareKeyboard.instance.isMetaPressed;

  final LogicalKeyboardKey baseKey;
  final bool ctrl;
  final bool shift;
  final bool alt;
  final bool meta;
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

  bool ctrl = false;
  bool shift = false;
  bool alt = false;
  bool meta = false;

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

bool _modifiersMatchSnapshot(HotkeyEventSnapshot s, ParsedHotkey p) {
  if (p.ctrl && !p.meta && defaultTargetPlatform == TargetPlatform.macOS) {
    return (s.ctrl || s.meta) && p.shift == s.shift && p.alt == s.alt;
  }
  return p.ctrl == s.ctrl &&
      p.shift == s.shift &&
      p.alt == s.alt &&
      p.meta == s.meta;
}

bool _isBareLetterPattern(ParsedHotkey p) {
  if (p.ctrl || p.shift || p.alt || p.meta) return false;
  if (p.mainToken.length != 1) return false;
  final c = p.mainToken.codeUnitAt(0);
  return c >= 0x61 && c <= 0x7a;
}

bool hotkeyMatchesParsedSnapshot(HotkeyEventSnapshot s, ParsedHotkey p) {
  if (!_modifiersMatchSnapshot(s, p)) return false;
  if (_isBareLetterPattern(p)) {
    if (s.ctrl || s.meta || s.alt || s.shift) return false;
  }
  final target = p.targetKey;
  return target != null && s.baseKey == target;
}

bool hotkeyMatchesParsed(KeyEvent event, ParsedHotkey p) {
  if (event is! KeyDownEvent) return false;
  return hotkeyMatchesParsedSnapshot(HotkeyEventSnapshot.fromEvent(event), p);
}

bool hotkeyMatchesBinding(KeyEvent event, String binding) {
  try {
    return hotkeyMatchesParsed(event, parseHotkeyString(binding));
  } on FormatException {
    return false;
  }
}

/// Shifted punctuation the platforms report as its own logical key (Linux and
/// macOS send `?` for Shift+/, `<` for Shift+, …), mapped back to the key that
/// bindings name.
final Map<LogicalKeyboardKey, LogicalKeyboardKey> _shiftedToBase = {
  LogicalKeyboardKey.question: LogicalKeyboardKey.slash,
  LogicalKeyboardKey.less: LogicalKeyboardKey.comma,
  LogicalKeyboardKey.greater: LogicalKeyboardKey.period,
  LogicalKeyboardKey.braceLeft: LogicalKeyboardKey.bracketLeft,
  LogicalKeyboardKey.braceRight: LogicalKeyboardKey.bracketRight,
  LogicalKeyboardKey.colon: LogicalKeyboardKey.semicolon,
  LogicalKeyboardKey.quote: LogicalKeyboardKey.quoteSingle,
  LogicalKeyboardKey.underscore: LogicalKeyboardKey.minus,
  LogicalKeyboardKey.add: LogicalKeyboardKey.equal,
  LogicalKeyboardKey.tilde: LogicalKeyboardKey.backquote,
  LogicalKeyboardKey.bar: LogicalKeyboardKey.backslash,
};

/// US-position punctuation by physical key, used only when the logical key is
/// not one the bindings know (layouts or IMEs that report another character).
final Map<PhysicalKeyboardKey, LogicalKeyboardKey> _physicalPunctuation = {
  PhysicalKeyboardKey.slash: LogicalKeyboardKey.slash,
  PhysicalKeyboardKey.comma: LogicalKeyboardKey.comma,
  PhysicalKeyboardKey.period: LogicalKeyboardKey.period,
  PhysicalKeyboardKey.bracketLeft: LogicalKeyboardKey.bracketLeft,
  PhysicalKeyboardKey.bracketRight: LogicalKeyboardKey.bracketRight,
  PhysicalKeyboardKey.semicolon: LogicalKeyboardKey.semicolon,
  PhysicalKeyboardKey.quote: LogicalKeyboardKey.quoteSingle,
  PhysicalKeyboardKey.minus: LogicalKeyboardKey.minus,
  PhysicalKeyboardKey.equal: LogicalKeyboardKey.equal,
  PhysicalKeyboardKey.backquote: LogicalKeyboardKey.backquote,
  PhysicalKeyboardKey.backslash: LogicalKeyboardKey.backslash,
};

final Set<LogicalKeyboardKey> _basePunctuationKeys = {
  LogicalKeyboardKey.slash,
  LogicalKeyboardKey.comma,
  LogicalKeyboardKey.period,
  LogicalKeyboardKey.bracketLeft,
  LogicalKeyboardKey.bracketRight,
  LogicalKeyboardKey.semicolon,
  LogicalKeyboardKey.quoteSingle,
  LogicalKeyboardKey.minus,
  LogicalKeyboardKey.equal,
  LogicalKeyboardKey.backquote,
  LogicalKeyboardKey.backslash,
};

/// The unshifted key a binding names for [event]: shifted punctuation folds
/// back to its base key, and unknown punctuation falls back to the physical
/// key's US position.
LogicalKeyboardKey hotkeyBaseKey(KeyEvent event) {
  final logical = event.logicalKey;
  final base = _shiftedToBase[logical];
  if (base != null) return base;
  if (_basePunctuationKeys.contains(logical)) return logical;
  final isPrintable =
      logical.keyId <= LogicalKeyboardKey.valueMask &&
      !(logical.keyId >= 0x61 && logical.keyId <= 0x7a) &&
      !(logical.keyId >= 0x30 && logical.keyId <= 0x39) &&
      logical != LogicalKeyboardKey.space;
  if (isPrintable) {
    return _physicalPunctuation[event.physicalKey] ?? logical;
  }
  return logical;
}

const _letterKeys = <LogicalKeyboardKey>[
  LogicalKeyboardKey.keyA,
  LogicalKeyboardKey.keyB,
  LogicalKeyboardKey.keyC,
  LogicalKeyboardKey.keyD,
  LogicalKeyboardKey.keyE,
  LogicalKeyboardKey.keyF,
  LogicalKeyboardKey.keyG,
  LogicalKeyboardKey.keyH,
  LogicalKeyboardKey.keyI,
  LogicalKeyboardKey.keyJ,
  LogicalKeyboardKey.keyK,
  LogicalKeyboardKey.keyL,
  LogicalKeyboardKey.keyM,
  LogicalKeyboardKey.keyN,
  LogicalKeyboardKey.keyO,
  LogicalKeyboardKey.keyP,
  LogicalKeyboardKey.keyQ,
  LogicalKeyboardKey.keyR,
  LogicalKeyboardKey.keyS,
  LogicalKeyboardKey.keyT,
  LogicalKeyboardKey.keyU,
  LogicalKeyboardKey.keyV,
  LogicalKeyboardKey.keyW,
  LogicalKeyboardKey.keyX,
  LogicalKeyboardKey.keyY,
  LogicalKeyboardKey.keyZ,
];

const _functionKeyBases = <LogicalKeyboardKey>[
  LogicalKeyboardKey.f1,
  LogicalKeyboardKey.f2,
  LogicalKeyboardKey.f3,
  LogicalKeyboardKey.f4,
  LogicalKeyboardKey.f5,
  LogicalKeyboardKey.f6,
  LogicalKeyboardKey.f7,
  LogicalKeyboardKey.f8,
  LogicalKeyboardKey.f9,
  LogicalKeyboardKey.f10,
  LogicalKeyboardKey.f11,
  LogicalKeyboardKey.f12,
];

LogicalKeyboardKey? _logicalKeyForMainToken(String main) {
  switch (main) {
    case 'space':
      return LogicalKeyboardKey.space;
    case 'escape':
      return LogicalKeyboardKey.escape;
    case 'enter':
    case 'return':
      return LogicalKeyboardKey.enter;
    case 'tab':
      return LogicalKeyboardKey.tab;
    case 'backspace':
      return LogicalKeyboardKey.backspace;
    case 'delete':
      return LogicalKeyboardKey.delete;
    case 'comma':
      return LogicalKeyboardKey.comma;
    case 'period':
      return LogicalKeyboardKey.period;
    case 'slash':
      return LogicalKeyboardKey.slash;
    case 'backslash':
      return LogicalKeyboardKey.backslash;
    case 'minus':
      return LogicalKeyboardKey.minus;
    case 'equal':
      return LogicalKeyboardKey.equal;
    case 'semicolon':
      return LogicalKeyboardKey.semicolon;
    case 'quote':
    case 'apostrophe':
      return LogicalKeyboardKey.quoteSingle;
    case 'bracketleft':
    case '[':
      return LogicalKeyboardKey.bracketLeft;
    case 'bracketright':
    case ']':
      return LogicalKeyboardKey.bracketRight;
    case 'arrowleft':
      return LogicalKeyboardKey.arrowLeft;
    case 'arrowright':
      return LogicalKeyboardKey.arrowRight;
    case 'arrowup':
      return LogicalKeyboardKey.arrowUp;
    case 'arrowdown':
      return LogicalKeyboardKey.arrowDown;
  }

  if (main.length == 1) {
    final code = main.codeUnitAt(0);
    if (code >= 0x61 && code <= 0x7a) {
      return _letterKeys[code - 0x61];
    }
    switch (main) {
      case '/':
        return LogicalKeyboardKey.slash;
      case '`':
        return LogicalKeyboardKey.backquote;
      case '[':
        return LogicalKeyboardKey.bracketLeft;
      case ']':
        return LogicalKeyboardKey.bracketRight;
      case ',':
        return LogicalKeyboardKey.comma;
      case '.':
        return LogicalKeyboardKey.period;
      case ';':
        return LogicalKeyboardKey.semicolon;
      case '\'':
        return LogicalKeyboardKey.quoteSingle;
      case '-':
        return LogicalKeyboardKey.minus;
      case '=':
        return LogicalKeyboardKey.equal;
    }
  }

  if (main.startsWith('f')) {
    final n = int.tryParse(main.substring(1));
    if (n != null && n >= 1 && n <= 12) {
      return _functionKeyBases[n - 1];
    }
  }

  return null;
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

/// Builds a web-style binding string from a key event (for customization capture).
String? serializeChordFromKeyEvent(KeyDownEvent event) {
  final hk = HardwareKeyboard.instance;
  final mods = <String>[];
  if (hk.isControlPressed) mods.add('ctrl');
  if (hk.isShiftPressed) mods.add('shift');
  if (hk.isAltPressed) mods.add('alt');
  if (hk.isMetaPressed) mods.add('meta');

  final key = hotkeyBaseKey(event);

  if (hk.isShiftPressed &&
      !hk.isControlPressed &&
      !hk.isAltPressed &&
      !hk.isMetaPressed &&
      key == LogicalKeyboardKey.bracketLeft) {
    return '{';
  }
  if (hk.isShiftPressed &&
      !hk.isControlPressed &&
      !hk.isAltPressed &&
      !hk.isMetaPressed &&
      key == LogicalKeyboardKey.bracketRight) {
    return '}';
  }

  String? mainToken;
  if (key == LogicalKeyboardKey.space) {
    mainToken = 'space';
  } else if (key == LogicalKeyboardKey.escape) {
    mainToken = 'escape';
  } else if (key == LogicalKeyboardKey.enter) {
    mainToken = 'enter';
  } else if (key == LogicalKeyboardKey.tab) {
    mainToken = 'tab';
  } else if (key == LogicalKeyboardKey.backspace) {
    mainToken = 'backspace';
  } else if (key == LogicalKeyboardKey.delete) {
    mainToken = 'delete';
  } else if (key == LogicalKeyboardKey.comma) {
    mainToken = 'comma';
  } else if (key == LogicalKeyboardKey.period) {
    mainToken = 'period';
  } else if (key == LogicalKeyboardKey.slash) {
    mainToken = hk.isShiftPressed ? 'slash' : '/';
  } else if (key == LogicalKeyboardKey.bracketLeft) {
    mainToken = '[';
  } else if (key == LogicalKeyboardKey.bracketRight) {
    mainToken = ']';
  } else if (key == LogicalKeyboardKey.backslash) {
    mainToken = 'backslash';
  } else if (key == LogicalKeyboardKey.minus) {
    mainToken = 'minus';
  } else if (key == LogicalKeyboardKey.equal) {
    mainToken = 'equal';
  } else if (key == LogicalKeyboardKey.arrowLeft) {
    mainToken = 'arrowleft';
  } else if (key == LogicalKeyboardKey.arrowRight) {
    mainToken = 'arrowright';
  } else if (key == LogicalKeyboardKey.arrowUp) {
    mainToken = 'arrowup';
  } else if (key == LogicalKeyboardKey.arrowDown) {
    mainToken = 'arrowdown';
  } else {
    for (var i = 0; i < _letterKeys.length; i++) {
      if (key == _letterKeys[i]) {
        mainToken = String.fromCharCode(0x61 + i);
        break;
      }
    }
  }

  if (mainToken == null) return null;
  if (mods.isEmpty) return mainToken;
  return '${mods.join('+')}+$mainToken';
}
