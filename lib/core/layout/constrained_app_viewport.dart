/// Root viewport: keeps a sensible minimum width so mobile layouts are not crushed.
library;

import 'package:material_ui/material_ui.dart';

/// Minimum logical width for the app shell. Narrower host windows scale down cleanly.
const double kMinAppViewportWidth = 360;

/// Wraps the routed subtree so widths below [kMinAppViewportWidth] scale down
/// proportionally without installing a root horizontal scroll view that would
/// compete with nested horizontal gestures (such as [TabBarView] or sliders).
class ConstrainedAppViewport extends StatelessWidget {
  const ConstrainedAppViewport({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final mq = MediaQuery.sizeOf(context);
        final h = constraints.maxHeight.isFinite
            ? constraints.maxHeight
            : mq.height;
        final w = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : kMinAppViewportWidth;
        if (w <= 0 || h <= 0) {
          return const SizedBox.shrink();
        }
        if (w >= kMinAppViewportWidth) {
          return SizedBox(width: w, height: h, child: child);
        }
        final scale = w / kMinAppViewportWidth;
        return FittedBox(
          fit: BoxFit.contain,
          alignment: AlignmentDirectional.topStart,
          child: SizedBox(
            width: kMinAppViewportWidth,
            height: h / scale,
            child: child,
          ),
        );
      },
    );
  }
}
