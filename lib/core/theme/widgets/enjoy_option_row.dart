/// Duet selectable row primitive for sheets, pickers, and anchored menus.
library;

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:material_ui/material_ui.dart';

class EnjoyOptionRow extends StatelessWidget {
  const EnjoyOptionRow({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.selected = false,
    this.showSelectedCheck = true,
    this.destructive = false,
    this.enabled = true,
    this.onTap,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    this.minHeight = 44,
    this.titleStyle,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final bool selected;
  final bool showSelectedCheck;
  final bool destructive;
  final bool enabled;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final double minHeight;
  final TextStyle? titleStyle;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final active = enabled && onTap != null;
    final radius = BorderRadius.circular(t.radiusControl - 1);

    final fg = destructive
        ? t.danger
        : !enabled
        ? t.ink3
        : selected
        ? t.ink
        : t.ink;

    final effectiveTitleStyle = (titleStyle ?? tt.bodyMedium)?.copyWith(
      fontSize: titleStyle?.fontSize ?? 14.5,
      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
      letterSpacing: enjoyLetterSpacing(context, -0.1),
      color: fg,
    );

    final Widget? resolvedTrailing =
        trailing ??
        (selected && showSelectedCheck
            ? Icon(EnjoyIcons.check, size: 17, color: t.brandInk)
            : null);

    return EnjoyPressable(
      onTap: active ? onTap : null,
      selected: selected,
      borderRadius: radius,
      pressedScale: 0.99,
      washColor: destructive ? t.danger : t.sunk,
      child: AnimatedContainer(
        duration: t.motionFast,
        curve: Curves.easeOutCubic,
        constraints: BoxConstraints(minHeight: minHeight),
        padding: padding,
        decoration: ShapeDecoration(
          color: selected ? t.sunk.withValues(alpha: 0.72) : Colors.transparent,
          shape: RoundedSuperellipseBorder(borderRadius: radius),
        ),
        child: Row(
          children: [
            if (leading != null) ...[
              IconTheme(
                data: IconThemeData(
                  size: 19,
                  color: destructive
                      ? t.danger
                      : !enabled
                      ? t.ink3
                      : t.ink2,
                ),
                child: leading!,
              ),
              SizedBox(width: t.space12),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: effectiveTitleStyle,
                  ),
                  if (subtitle != null && subtitle!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: tt.bodySmall?.copyWith(
                        fontSize: 12.5,
                        color: t.ink3,
                        height: 1.35,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (resolvedTrailing != null) ...[
              SizedBox(width: t.space12),
              resolvedTrailing,
            ],
          ],
        ),
      ),
    );
  }
}
