/// Flutter [LogicalKeyboardKey] and [PhysicalKeyboardKey] lookup tables for
/// desktop hotkey matching and token resolution.
library;

import 'package:flutter/services.dart';

import 'package:enjoy_player/features/hotkeys/domain/hotkey_parser.dart';

/// Shifted punctuation the platforms report as its own logical key (Linux and
/// macOS send `?` for Shift+/, `<` for Shift+, …), mapped back to the key that
/// bindings name.
final Map<LogicalKeyboardKey, LogicalKeyboardKey> hotkeyShiftedToBaseKeys = {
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
final Map<PhysicalKeyboardKey, LogicalKeyboardKey>
hotkeyPhysicalPunctuationKeys = {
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

/// Unshifted punctuation keys named by bindings, derived from
/// [hotkeyShiftedToBaseKeys].
final Set<LogicalKeyboardKey> hotkeyBasePunctuationKeys =
    hotkeyShiftedToBaseKeys.values.toSet();

const hotkeyLetterKeys = <LogicalKeyboardKey>[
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

const hotkeyFunctionKeyBases = <LogicalKeyboardKey>[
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

/// Resolves a normalized [ParsedHotkey.mainToken] to its [LogicalKeyboardKey].
LogicalKeyboardKey? logicalKeyForMainToken(String main) {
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
      return hotkeyLetterKeys[code - 0x61];
    }
    switch (main) {
      case '/':
        return LogicalKeyboardKey.slash;
      case '`':
        return LogicalKeyboardKey.backquote;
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
      return hotkeyFunctionKeyBases[n - 1];
    }
  }

  return null;
}

extension ParsedHotkeyLogicalKey on ParsedHotkey {
  /// Resolved [LogicalKeyboardKey] for [mainToken], or null if unknown.
  LogicalKeyboardKey? get targetKey => logicalKeyForMainToken(mainToken);
}
