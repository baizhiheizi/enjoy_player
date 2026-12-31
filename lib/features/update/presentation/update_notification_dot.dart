/// Small red notification dot for pending app updates.
library;

import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// Compact unread-style indicator used on Profile / Settings entry points.
class UpdateNotificationDot extends StatelessWidget {
  const UpdateNotificationDot({
    super.key,
    this.size = 8,
    this.ringColor,
    this.semanticsLabel,
  });

  final double size;
  final Color? ringColor;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final resolvedRing = ringColor ?? Theme.of(context).colorScheme.surface;
    final dot = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: t.danger,
        shape: BoxShape.circle,
        border: Border.all(color: resolvedRing, width: size >= 8 ? 1.5 : 1),
      ),
    );
    final label = semanticsLabel;
    if (label == null || label.isEmpty) return dot;
    return Semantics(label: label, container: true, child: dot);
  }
}
