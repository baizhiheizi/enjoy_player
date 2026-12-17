/// Parsed palette and compositor rounding snapshot from Omarchy theme state.
library;

import 'package:material_ui/material_ui.dart';

/// Resolved Omarchy theme palette plus Hyprland window corner rounding.
@immutable
class OmarchyPalette {
  const OmarchyPalette({
    required this.brightness,
    required this.background,
    required this.darkBackground,
    required this.darkerBackground,
    required this.lighterBackground,
    required this.foreground,
    required this.lightForeground,
    required this.darkForeground,
    required this.accent,
    required this.selection,
    required this.muted,
    required this.red,
    required this.green,
    required this.yellow,
    required this.orange,
    required this.blue,
    required this.cyan,
    required this.magenta,
    this.rounding = 0,
  });

  final Brightness brightness;
  final Color background;
  final Color darkBackground;
  final Color darkerBackground;
  final Color lighterBackground;
  final Color foreground;
  final Color lightForeground;
  final Color darkForeground;
  final Color accent;
  final Color selection;
  final Color muted;
  final Color red;
  final Color green;
  final Color yellow;
  final Color orange;
  final Color blue;
  final Color cyan;
  final Color magenta;
  final int rounding;

  OmarchyPalette copyWith({
    Brightness? brightness,
    Color? background,
    Color? darkBackground,
    Color? darkerBackground,
    Color? lighterBackground,
    Color? foreground,
    Color? lightForeground,
    Color? darkForeground,
    Color? accent,
    Color? selection,
    Color? muted,
    Color? red,
    Color? green,
    Color? yellow,
    Color? orange,
    Color? blue,
    Color? cyan,
    Color? magenta,
    int? rounding,
  }) {
    return OmarchyPalette(
      brightness: brightness ?? this.brightness,
      background: background ?? this.background,
      darkBackground: darkBackground ?? this.darkBackground,
      darkerBackground: darkerBackground ?? this.darkerBackground,
      lighterBackground: lighterBackground ?? this.lighterBackground,
      foreground: foreground ?? this.foreground,
      lightForeground: lightForeground ?? this.lightForeground,
      darkForeground: darkForeground ?? this.darkForeground,
      accent: accent ?? this.accent,
      selection: selection ?? this.selection,
      muted: muted ?? this.muted,
      red: red ?? this.red,
      green: green ?? this.green,
      yellow: yellow ?? this.yellow,
      orange: orange ?? this.orange,
      blue: blue ?? this.blue,
      cyan: cyan ?? this.cyan,
      magenta: magenta ?? this.magenta,
      rounding: rounding ?? this.rounding,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is OmarchyPalette &&
          brightness == other.brightness &&
          background == other.background &&
          darkBackground == other.darkBackground &&
          darkerBackground == other.darkerBackground &&
          lighterBackground == other.lighterBackground &&
          foreground == other.foreground &&
          lightForeground == other.lightForeground &&
          darkForeground == other.darkForeground &&
          accent == other.accent &&
          selection == other.selection &&
          muted == other.muted &&
          red == other.red &&
          green == other.green &&
          yellow == other.yellow &&
          orange == other.orange &&
          blue == other.blue &&
          cyan == other.cyan &&
          magenta == other.magenta &&
          rounding == other.rounding;

  @override
  int get hashCode => Object.hash(
    brightness,
    background,
    darkBackground,
    darkerBackground,
    lighterBackground,
    foreground,
    lightForeground,
    darkForeground,
    accent,
    selection,
    muted,
    red,
    green,
    yellow,
    orange,
    blue,
    cyan,
    magenta,
    rounding,
  );
}

const Color _kFallbackDarkBg = Color(0xFF0E0E10);
const Color _kFallbackDarkFg = Color(0xFFE6E6E9);
const Color _kFallbackLightBg = Color(0xFFF5F6F8);
const Color _kFallbackLightFg = Color(0xFF12141A);
const Color _kFallbackAccent = Color(0xFFFFD60A);
const Color _kFallbackRed = Color(0xFFF7768E);
const Color _kFallbackGreen = Color(0xFF9ECE6A);
const Color _kFallbackYellow = Color(0xFFE0AF68);
const Color _kFallbackBlue = Color(0xFF7AA2F7);
const Color _kFallbackMagenta = Color(0xFFBB9AF7);
const Color _kFallbackCyan = Color(0xFF7DCFFF);

/// Parses an Omarchy `colors.toml` file into an [OmarchyPalette], returning
/// `null` when neither `background` nor `foreground` can be resolved.
OmarchyPalette? parseOmarchyColorsToml(
  String content, {
  bool hasLightModeMarker = false,
  int rounding = 0,
}) {
  final raw = _parseTomlKeyValues(content);
  if (raw.isEmpty) return null;

  final parsedBg = _resolveColor(raw, const ['background', 'bg', 'color0']);
  final parsedFg = _resolveColor(raw, const ['foreground', 'fg', 'color7']);
  if (parsedBg == null && parsedFg == null) {
    return null;
  }

  final modeRaw = raw['mode']?.toLowerCase();
  final Brightness brightness;
  if (modeRaw == 'light') {
    brightness = Brightness.light;
  } else if (modeRaw == 'dark') {
    brightness = Brightness.dark;
  } else if (hasLightModeMarker) {
    brightness = Brightness.light;
  } else if (parsedBg != null) {
    brightness = parsedBg.computeLuminance() > 0.5
        ? Brightness.light
        : Brightness.dark;
  } else {
    brightness = parsedFg!.computeLuminance() < 0.5
        ? Brightness.light
        : Brightness.dark;
  }

  final light = brightness == Brightness.light;
  final background = parsedBg ?? (light ? _kFallbackLightBg : _kFallbackDarkBg);
  final foreground = parsedFg ?? (light ? _kFallbackLightFg : _kFallbackDarkFg);

  final darkBackground =
      _resolveColor(raw, const ['dark_background']) ??
      Color.lerp(
        background,
        light ? const Color(0xFFDCDFE4) : Colors.black,
        light ? 0.45 : 0.25,
      )!;
  final darkerBackground =
      _resolveColor(raw, const ['darker_background']) ??
      Color.lerp(
        darkBackground,
        light ? const Color(0xFFCDD2DA) : Colors.black,
        light ? 0.40 : 0.35,
      )!;
  final lighterBackground =
      _resolveColor(raw, const ['lighter_background']) ??
      Color.lerp(
        background,
        light ? Colors.white : foreground,
        light ? 0.65 : 0.08,
      )!;

  final darkForeground =
      _resolveColor(raw, const ['dark_foreground']) ??
      Color.lerp(foreground, background, 0.48)!;
  final lightForeground =
      _resolveColor(raw, const ['light_foreground']) ??
      Color.lerp(foreground, background, 0.22)!;

  final muted =
      _resolveColor(raw, const ['muted', 'color8', 'dark_foreground']) ??
      Color.lerp(foreground, background, 0.52)!;
  final selection =
      _resolveColor(raw, const [
        'selection',
        'selection_background',
        'color8',
        'background',
      ]) ??
      Color.lerp(background, foreground, 0.14)!;

  final red = _resolveColor(raw, const ['red', 'color1']) ?? _kFallbackRed;
  final green =
      _resolveColor(raw, const ['green', 'color2']) ?? _kFallbackGreen;
  final yellow =
      _resolveColor(raw, const ['yellow', 'color3']) ?? _kFallbackYellow;
  final orange =
      _resolveColor(raw, const ['orange', 'yellow', 'color3']) ?? yellow;
  final blue = _resolveColor(raw, const ['blue', 'color4']) ?? _kFallbackBlue;
  final magenta =
      _resolveColor(raw, const ['magenta', 'color5', 'purple']) ??
      _kFallbackMagenta;
  final cyan = _resolveColor(raw, const ['cyan', 'color6']) ?? _kFallbackCyan;
  final accent =
      _resolveColor(raw, const [
        'accent',
        'blue',
        'color4',
        'cyan',
        'color6',
      ]) ??
      _kFallbackAccent;

  return OmarchyPalette(
    brightness: brightness,
    background: background,
    darkBackground: darkBackground,
    darkerBackground: darkerBackground,
    lighterBackground: lighterBackground,
    foreground: foreground,
    lightForeground: lightForeground,
    darkForeground: darkForeground,
    accent: accent,
    selection: selection,
    muted: muted,
    red: red,
    green: green,
    yellow: yellow,
    orange: orange,
    blue: blue,
    cyan: cyan,
    magenta: magenta,
    rounding: rounding < 0 ? 0 : rounding,
  );
}

Map<String, String> _parseTomlKeyValues(String content) {
  final out = <String, String>{};
  for (final rawLine in content.split('\n')) {
    final trimmed = rawLine.trim();
    if (trimmed.isEmpty || trimmed.startsWith('#') || trimmed.startsWith('[')) {
      continue;
    }
    final eq = trimmed.indexOf('=');
    if (eq <= 0) continue;
    final key = trimmed.substring(0, eq).trim();
    if (key.isEmpty) continue;
    final val = _extractTomlScalar(trimmed.substring(eq + 1));
    if (val != null && val.isNotEmpty) {
      out[key] = val;
    }
  }
  return out;
}

String? _extractTomlScalar(String rawValue) {
  final trimmed = rawValue.trim();
  if (trimmed.isEmpty) return null;
  final first = trimmed[0];
  if (first == '"' || first == "'") {
    final end = trimmed.indexOf(first, 1);
    if (end <= 1) return null;
    return trimmed.substring(1, end).trim();
  }
  final buf = StringBuffer();
  for (var i = 0; i < trimmed.length; i++) {
    final ch = trimmed[i];
    if (ch == ' ' || ch == '\t') break;
    if (i > 0 && ch == '#') break;
    buf.write(ch);
  }
  final value = buf.toString().trim();
  return value.isEmpty ? null : value;
}

Color? _resolveColor(Map<String, String> raw, List<String> keys) {
  for (final key in keys) {
    final value = raw[key];
    if (value == null) continue;
    final parsed = _parseHexColor(value);
    if (parsed != null) return parsed;
  }
  return null;
}

Color? _parseHexColor(String value) {
  var hex = value.trim();
  if (hex.startsWith('#')) {
    hex = hex.substring(1);
  } else if (hex.startsWith('0x') || hex.startsWith('0X')) {
    hex = hex.substring(2);
  } else {
    return null;
  }

  if (hex.length == 3) {
    hex = '${hex[0]}${hex[0]}${hex[1]}${hex[1]}${hex[2]}${hex[2]}';
  }
  if (hex.length == 6) {
    final rgb = int.tryParse(hex, radix: 16);
    if (rgb == null) return null;
    return Color(0xFF000000 | rgb);
  }
  if (hex.length == 8) {
    final rgba = int.tryParse(hex, radix: 16);
    if (rgba == null) return null;
    final r = (rgba >> 24) & 0xFF;
    final g = (rgba >> 16) & 0xFF;
    final b = (rgba >> 8) & 0xFF;
    final a = rgba & 0xFF;
    return Color.fromARGB(a, r, g, b);
  }
  return null;
}
