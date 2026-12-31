/// A Settings section that renders its child with optional card wrapping.
library;

import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:material_ui/material_ui.dart';

class SettingsCollapsibleSection extends StatelessWidget {
  const SettingsCollapsibleSection({
    super.key,
    required this.title,
    required this.hint,
    required this.icon,
    required this.collapsed,
    required this.onToggle,
    required this.child,
    this.needsAttention = false,
    this.wrapInCard = true,
  });

  final String title;
  final String hint;
  final IconData icon;
  final bool collapsed;
  final VoidCallback onToggle;
  final Widget child;
  final bool needsAttention;
  final bool wrapInCard;

  @override
  Widget build(BuildContext context) {
    return wrapInCard
        ? EnjoyCard(padding: EdgeInsets.zero, clip: true, child: child)
        : child;
  }
}
