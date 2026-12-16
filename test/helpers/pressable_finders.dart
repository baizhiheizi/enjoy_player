import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';

/// The focus-ring side [EnjoyPressable] paints for the first pressable under
/// [of] (`BorderSide.none` when the ring is hidden).
BorderSide pressableFocusRingSide(WidgetTester tester, Finder of) {
  final pressable = find.descendant(
    of: of,
    matching: find.byType(EnjoyPressable),
  );
  final boxes = tester.widgetList<DecoratedBox>(
    find.descendant(of: pressable, matching: find.byType(DecoratedBox)),
  );
  for (final box in boxes) {
    if (box.position == DecorationPosition.foreground &&
        box.decoration is ShapeDecoration) {
      final shape = (box.decoration as ShapeDecoration).shape;
      if (shape is OutlinedBorder) return shape.side;
    }
  }
  return BorderSide.none;
}
