/// Overlay colors shared by media card artwork pills, scrims, and controls.
library;

import 'package:material_ui/material_ui.dart';

/// Intentionally theme-independent fixed black/white overlay colors over artwork.
abstract final class MediaCardOverlayColors {
  static const Color transparent = Color(0x00000000);
  static const Color foreground = Color(0xFFFFFFFF);
  static const Color scrimTopResting = Color(0x15000000);
  static const Color scrimBottomResting = Color(0x27000000);
  static const Color scrimTopHover = Color(0x1E000000);
  static const Color scrimBottomHover = Color(0x38000000);
  static const Color monoChipFill = Color(0x8C0C0E12);
  static const Color glassPillFill = Color(0x99000000);
  static const Color syncBadgeSyncedFill = Color(0xE616A36A);
  static const Color hairlineLight = Color(0x1416161D);
  static const Color playGlyphShadow = Color(0x40000000);
  static const Color playGlyphIcon = Color(0xFF16161D);
  static const Color addingScrim = Color(0x73000000);
  static const Color glassIconButtonFill = Color(0x8C000000);
  static const Color glassIconButtonHover = Color(0x33FFFFFF);
}
