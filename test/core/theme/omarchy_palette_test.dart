import 'package:enjoy_player/core/theme/omarchy_palette.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('parseOmarchyColorsToml', () {
    test('parses Nord colors.toml with quoted hex values', () {
      const toml = '''
mode = "dark"

accent = "#81a1c1"
selection = "#434c5e"
muted = "#4c566a"

background = "#2e3440"
dark_background = "#222730"
darker_background = "#191c23"
lighter_background = "#3b4252"

foreground = "#d8dee9"
dark_foreground = "#667080"
light_foreground = "#adb5c4"

red = "#bf616a"
yellow = "#ebcb8b"
orange = "#d5967a"
green = "#a3be8c"
cyan = "#88c0d0"
blue = "#81a1c1"
magenta = "#b48ead"
''';

      final palette = parseOmarchyColorsToml(toml, rounding: 8);
      expect(palette, isNotNull);
      expect(palette!.brightness, Brightness.dark);
      expect(palette.background, const Color(0xFF2E3440));
      expect(palette.darkBackground, const Color(0xFF222730));
      expect(palette.darkerBackground, const Color(0xFF191C23));
      expect(palette.lighterBackground, const Color(0xFF3B4252));
      expect(palette.foreground, const Color(0xFFD8DEE9));
      expect(palette.accent, const Color(0xFF81A1C1));
      expect(palette.selection, const Color(0xFF434C5E));
      expect(palette.muted, const Color(0xFF4C566A));
      expect(palette.red, const Color(0xFFBF616A));
      expect(palette.green, const Color(0xFFA3BE8C));
      expect(palette.yellow, const Color(0xFFEBCB8B));
      expect(palette.orange, const Color(0xFFD5967A));
      expect(palette.blue, const Color(0xFF81A1C1));
      expect(palette.cyan, const Color(0xFF88C0D0));
      expect(palette.magenta, const Color(0xFFB48EAD));
      expect(palette.rounding, 8);
    });

    test('parses bare values, trailing comments, and alias fallbacks', () {
      const toml = '''
# Comment line
bg = #eff1f5 # Catppuccin Latte base
fg = '#4c4f69'
color1 = #d20f39
color2 = #40a02b
color3 = #df8e1d
color4 = #1e66f5
purple = #8839ef
color6 = #179299
color8 = #8c8fa1
''';

      final palette = parseOmarchyColorsToml(toml);
      expect(palette, isNotNull);
      expect(palette!.brightness, Brightness.light);
      expect(palette.background, const Color(0xFFEFF1F5));
      expect(palette.foreground, const Color(0xFF4C4F69));
      expect(palette.accent, const Color(0xFF1E66F5));
      expect(palette.magenta, const Color(0xFF8839EF));
      expect(palette.muted, const Color(0xFF8C8FA1));
      expect(palette.selection, const Color(0xFF8C8FA1));
    });

    test('respects mode, light.mode marker, and luminance precedence', () {
      const darkBgWithLightMode = '''
mode = "light"
background = "#101014"
foreground = "#eeeeee"
''';
      expect(
        parseOmarchyColorsToml(darkBgWithLightMode)?.brightness,
        Brightness.light,
      );

      const noModeDarkBgWithMarker = '''
background = "#101014"
foreground = "#eeeeee"
''';
      expect(
        parseOmarchyColorsToml(
          noModeDarkBgWithMarker,
          hasLightModeMarker: true,
        )?.brightness,
        Brightness.light,
      );
      expect(
        parseOmarchyColorsToml(noModeDarkBgWithMarker)?.brightness,
        Brightness.dark,
      );
    });

    test('returns null for empty or invalid content', () {
      expect(parseOmarchyColorsToml(''), isNull);
      expect(parseOmarchyColorsToml('accent = "#81a1c1"\n'), isNull);
    });
  });
}
