/// Display-only formatting for hotkey strings (subset of web `format-hotkey`).
library;

import 'package:flutter/foundation.dart';

/// Tokens for UI key-cap rows (same rules as [formatHotkeyForDisplay]).
List<String> hotkeyDisplayTokens(String binding) {
  final s = binding.trim().toLowerCase();
  if (s == 'shift+slash') return const ['?'];
  if (s == 'shift+comma') return const ['<'];
  if (s == 'shift+period') return const ['>'];
  final mac = defaultTargetPlatform == TargetPlatform.macOS;

  final parts = s
      .split('+')
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toList();
  if (parts.isEmpty) return [binding];

  final out = <String>[];
  for (final p in parts) {
    switch (p) {
      case 'ctrl':
      case 'control':
        out.add(mac ? '⌘' : 'Ctrl');
      case 'shift':
        out.add(mac ? '⇧' : 'Shift');
      case 'alt':
        out.add(mac ? '⌥' : 'Alt');
      case 'meta':
      case 'cmd':
        out.add(mac ? '⌘' : 'Win');
      case 'comma':
        out.add(',');
      case 'period':
        out.add('.');
      case 'slash':
        out.add('/');
      case 'space':
        out.add('Space');
      case 'escape':
        out.add('Esc');
      case 'enter':
      case 'return':
        out.add('Enter');
      case 'tab':
        out.add('Tab');
      case 'backspace':
        out.add('Backspace');
      case 'delete':
        out.add('Del');
      case 'arrowleft':
        out.add('←');
      case 'arrowright':
        out.add('→');
      case 'arrowup':
        out.add('↑');
      case 'arrowdown':
        out.add('↓');
      case '{':
        out.add('{');
      case '}':
        out.add('}');
      default:
        if (p.length == 1) {
          if (p == '[' || p == ']' || p == '/' || p == '\\') {
            out.add(p);
          } else if (p.codeUnitAt(0) >= 0x61 && p.codeUnitAt(0) <= 0x7a) {
            out.add(p.toUpperCase());
          } else {
            out.add(p);
          }
        } else {
          out.add(p);
        }
    }
  }
  return out;
}

/// Turns `shift+slash` into `?`, formats modifiers for UI labels.
String formatHotkeyForDisplay(String binding) =>
    hotkeyDisplayTokens(binding).join('+');
