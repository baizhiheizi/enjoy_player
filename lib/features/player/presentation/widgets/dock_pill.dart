/// Paper pill and sunk group primitives for the Duet player dock (ADR-0093).
library;

import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';

/// Dock paper pill: lifted paper stadium with a 36×36 icon chip and an
/// ellipsized 14px semibold label; [trailing] rides after the label inside
/// the right inset (e.g. an `Esc` keycap on desktop).
class DockPill extends StatelessWidget {
  const DockPill({
    required this.icon,
    required this.label,
    required this.chipColor,
    required this.inkColor,
    required this.tooltip,
    required this.onTap,
    required this.height,
    this.width,
    this.trailing = const [],
    super.key,
  });

  final IconData icon;
  final String label;
  final Color chipColor;
  final Color inkColor;
  final String tooltip;
  final VoidCallback onTap;
  final double height;
  final double? width;
  final List<Widget> trailing;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    return Tooltip(
      message: tooltip,
      child: EnjoyPressable(
        onTap: onTap,
        borderRadius: BorderRadius.circular(height / 2),
        pressedScale: 0.96,
        child: Container(
          width: width,
          height: height,
          padding: const EdgeInsetsDirectional.only(start: 8, end: 12),
          decoration: ShapeDecoration(
            color: t.paper,
            shape: const StadiumBorder(),
            shadows: t.shadowLift,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: chipColor,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 14, color: inkColor),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: inkColor,
                  ),
                ),
              ),
              ...trailing,
            ],
          ),
        ),
      ),
    );
  }
}

/// Sunk stadium wrapper grouping dock pills and rings with fixed 6px
/// separators; [phone] shrinks the group padding.
class DockPillGroup extends StatelessWidget {
  const DockPillGroup({required this.phone, required this.children, super.key});

  final bool phone;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    return Container(
      padding: EdgeInsets.all(phone ? 4 : 5),
      decoration: ShapeDecoration(color: t.sunk, shape: const StadiumBorder()),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (index, child) in children.indexed) ...[
            if (index > 0) const SizedBox(width: 6),
            child,
          ],
        ],
      ),
    );
  }
}
