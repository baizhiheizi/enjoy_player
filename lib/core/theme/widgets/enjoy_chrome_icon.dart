/// Chrome glyphs for shell / transport / settings, rendered from the Aurora
/// icon family ([EnjoyIcons]) so chrome and content icons share one
/// stroke language.
library;

import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:material_ui/material_ui.dart';

/// Semantic chrome glyphs (stable ids used by shell, transport, and tests).
enum EnjoyChromeGlyph {
  home,
  compass,
  library,
  vocabulary,
  craft,
  user,
  cc,
  volume,
  volumeOff,
  gear,
}

extension EnjoyChromeGlyphIcon on EnjoyChromeGlyph {
  /// Outline glyph (resting state).
  IconData get icon => switch (this) {
    EnjoyChromeGlyph.home => EnjoyIcons.home,
    EnjoyChromeGlyph.compass => EnjoyIcons.compassNav,
    EnjoyChromeGlyph.library => EnjoyIcons.libraryNav,
    EnjoyChromeGlyph.vocabulary => EnjoyIcons.book,
    EnjoyChromeGlyph.craft => EnjoyIcons.sparkle,
    EnjoyChromeGlyph.user => EnjoyIcons.personNav,
    EnjoyChromeGlyph.cc => EnjoyIcons.subtitles,
    EnjoyChromeGlyph.volume => EnjoyIcons.volume,
    EnjoyChromeGlyph.volumeOff => EnjoyIcons.volumeOff,
    EnjoyChromeGlyph.gear => EnjoyIcons.gear,
  };

  /// Filled glyph for selected / active states.
  IconData get filledIcon => switch (this) {
    EnjoyChromeGlyph.home => EnjoyIcons.homeFill,
    EnjoyChromeGlyph.compass => EnjoyIcons.compassNavFill,
    EnjoyChromeGlyph.library => EnjoyIcons.libraryNavFill,
    EnjoyChromeGlyph.vocabulary => EnjoyIcons.bookFill,
    EnjoyChromeGlyph.craft => EnjoyIcons.sparkleFill,
    EnjoyChromeGlyph.user => EnjoyIcons.personNavFill,
    EnjoyChromeGlyph.cc => EnjoyIcons.subtitlesFill,
    EnjoyChromeGlyph.volume => EnjoyIcons.volumeFill,
    EnjoyChromeGlyph.volumeOff => EnjoyIcons.volumeOffFill,
    EnjoyChromeGlyph.gear => EnjoyIcons.gearFill,
  };
}

/// Tinted chrome icon. Color and size follow [IconTheme] when omitted.
class EnjoyChromeIcon extends StatelessWidget {
  const EnjoyChromeIcon(
    this.glyph, {
    super.key,
    this.size,
    this.color,
    this.filled = false,
  });

  final EnjoyChromeGlyph glyph;
  final double? size;
  final Color? color;

  /// Render the filled variant (selected nav item, active toggle).
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Icon(
      filled ? glyph.filledIcon : glyph.icon,
      size: size,
      color: color,
    );
  }
}
