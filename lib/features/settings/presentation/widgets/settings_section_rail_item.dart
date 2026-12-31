/// One rail entry in the two-pane Settings desktop layout.
library;

import 'package:enjoy_player/core/theme/widgets/nav_item_pill.dart';
import 'package:material_ui/material_ui.dart';

class SettingsSectionRailItem extends StatelessWidget {
  const SettingsSectionRailItem({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.trailing,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return NavItemPill(
      icon: icon,
      label: label,
      selected: selected,
      onTap: onTap,
      trailing: trailing,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}
