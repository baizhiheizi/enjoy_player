/// Shared fade + slide transition for routes, popovers, and switchers
/// (ADR-0018).
library;

import 'package:material_ui/material_ui.dart';

/// Fades [child] in while it glides from [begin] to [Offset.zero].
///
/// A null [begin] skips the slide and a false [fade] skips the fade, so
/// callers that only need one of the two do not assemble it by hand.
/// Transition durations stay with the caller.
Widget enjoyFadeSlideTransition(
  Animation<double> animation,
  Widget child, {
  Offset? begin,
  Curve slideCurve = Curves.easeOutCubic,
  Curve fadeCurve = Curves.easeOutCubic,
  bool fade = true,
}) {
  Widget result = child;
  if (begin != null) {
    result = SlideTransition(
      position: Tween<Offset>(
        begin: begin,
        end: Offset.zero,
      ).animate(animation.drive(CurveTween(curve: slideCurve))),
      child: result,
    );
  }
  if (fade) {
    result = FadeTransition(
      opacity: animation.drive(CurveTween(curve: fadeCurve)),
      child: result,
    );
  }
  return result;
}
