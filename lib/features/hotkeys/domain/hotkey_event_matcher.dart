/// Desktop [KeyEvent] matching and chord serialization against [ParsedHotkey].
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'package:enjoy_player/features/hotkeys/domain/hotkey_key_tables.dart';
import 'package:enjoy_player/features/hotkeys/domain/hotkey_parser.dart';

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

bool _modifiersMatchSnapshot(HotkeyEventSnapshot s, ParsedHotkey p) {
  if (p.ctrl && !p.meta && defaultTargetPlatform == TargetPlatform.macOS) {
    return (s.ctrl || s.meta) && p.shift == s.shift && p.alt == s.alt;
  }
  return p.ctrl == s.ctrl &&
      p.shift == s.shift &&
      p.alt == s.alt &&
      p.meta == s.meta;
}

bool hotkeyMatchesParsedSnapshot(HotkeyEventSnapshot s, ParsedHotkey p) {
  if (!_modifiersMatchSnapshot(s, p)) return false;
  final target = p.targetKey;
  return target != null && s.baseKey == target;
}

bool hotkeyMatchesParsed(KeyEvent event, ParsedHotkey p) {
  if (event is! KeyDownEvent) return false;
  return hotkeyMatchesParsedSnapshot(HotkeyEventSnapshot.fromEvent(event), p);
}

@visibleForTesting
bool hotkeyMatchesBinding(KeyEvent event, String binding) {
  try {
    return hotkeyMatchesParsed(event, parseHotkeyString(binding));
  } on FormatException {
    return false;
  }
}

/// The unshifted key a binding names for [event]: shifted punctuation folds
/// back to its base key, and unknown punctuation falls back to the physical
/// key's US position.
LogicalKeyboardKey hotkeyBaseKey(KeyEvent event) {
  final logical = event.logicalKey;
  final base = hotkeyShiftedToBaseKeys[logical];
  if (base != null) return base;
  if (hotkeyBasePunctuationKeys.contains(logical)) return logical;
  final isPrintable =
      logical.keyId <= LogicalKeyboardKey.valueMask &&
      !(logical.keyId >= 0x61 && logical.keyId <= 0x7a) &&
      !(logical.keyId >= 0x30 && logical.keyId <= 0x39) &&
      logical != LogicalKeyboardKey.space;
  if (isPrintable) {
    return hotkeyPhysicalPunctuationKeys[event.physicalKey] ?? logical;
  }
  return logical;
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
    for (var i = 0; i < hotkeyLetterKeys.length; i++) {
      if (key == hotkeyLetterKeys[i]) {
        mainToken = String.fromCharCode(0x61 + i);
        break;
      }
    }
  }

  if (mainToken == null) return null;
  if (mods.isEmpty) return mainToken;
  return '${mods.join('+')}+$mainToken';
}
