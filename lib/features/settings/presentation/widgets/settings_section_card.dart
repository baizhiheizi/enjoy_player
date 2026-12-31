/// A Settings section card wrapping child rows in an [EnjoyCard].
library;

import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:material_ui/material_ui.dart';

class SettingsSectionCard extends StatelessWidget {
  const SettingsSectionCard({
    super.key,
    required this.title,
    required this.hint,
    required this.icon,
    required this.child,
    this.padding,
    this.headerTrailing,
  });

  final String title;
  final String hint;
  final IconData icon;
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final Widget? headerTrailing;

  @override
  Widget build(BuildContext context) {
    return EnjoyCard(
      padding: padding ?? EdgeInsets.zero,
      clip: true,
      child: child,
    );
  }
}
