import 'package:enjoy_player/core/theme/widgets/enjoy_chrome_icon.dart';
import 'package:flutter_test/flutter_test.dart';

Finder findChromeIcon(EnjoyChromeGlyph glyph) {
  return find.byWidgetPredicate(
    (widget) => widget is EnjoyChromeIcon && widget.glyph == glyph,
    description: 'EnjoyChromeIcon($glyph)',
  );
}

Finder findFilledChromeIcon(EnjoyChromeGlyph glyph) {
  return find.byWidgetPredicate(
    (widget) =>
        widget is EnjoyChromeIcon &&
        widget.glyph == glyph &&
        widget.filled == true,
    description: 'EnjoyChromeIcon($glyph, filled)',
  );
}
