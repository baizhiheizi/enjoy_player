/// A single settings row — icon tile, title, subtitle, value, chevron (Aurora
/// grouped-list row).
///
/// Generalized from the pre-redesign `_SettingsTile` in `settings_screen.dart`
/// so every extracted section (`sections/*.dart`) and the two-pane detail
/// pane share one row implementation. Preserves the compact/wide breakpoint
/// (320px) and decouples disabled styling onto [SettingsRow.enabled] so rows
/// with inline trailing controls stay full-contrast while capability-gated
/// rows can pass `enabled: false` (FR-007).
///
/// Set [responsive] to `false` when this row is placed inside an
/// [IntrinsicHeight] ancestor — the [LayoutBuilder] would cause layout
/// exceptions with intrinsic sizing. The row will render in its wide
/// (side-by-side) layout unconditionally.
library;

import 'dart:math' as math;

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_icon_tile.dart';
import 'package:material_ui/material_ui.dart';

class SettingsRow extends StatelessWidget {
  const SettingsRow({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.leadingIcon,
    this.leadingIconTone,
    this.valueBadge,
    this.trailing,
    this.showChevron = true,
    this.enabled = true,
    this.onTap,
    this.responsive = true,
    this.stackBelowWidth = kSettingsRowStackBelowWidth,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final IconData? leadingIcon;
  final EnjoyIconTileTone? leadingIconTone;
  final Widget? valueBadge;
  final Widget? trailing;
  final bool showChevron;
  final bool enabled;
  final VoidCallback? onTap;

  /// When `true` (default), wraps the row in a [LayoutBuilder] that switches
  /// to a stacked layout below [stackBelowWidth].  Set to `false` when the row is
  /// placed inside an [IntrinsicHeight] ancestor — the [LayoutBuilder] would
  /// cause layout exceptions with intrinsic sizing.
  final bool responsive;

  /// Row width (scaled by the text scaler) below which [valueBadge] and
  /// [trailing] wrap under the title; raise it for wide trailing controls
  /// such as a segmented control that cannot shrink.
  final double stackBelowWidth;

  @override
  Widget build(BuildContext context) {
    if (responsive && (valueBadge != null || trailing != null)) {
      return LayoutBuilder(
        builder: (ctx, constraints) {
          final stackBelow = MediaQuery.textScalerOf(ctx)
              .scale(stackBelowWidth);
          return _buildRow(
            ctx,
            compact: constraints.maxWidth < stackBelow,
            rowWidth: constraints.maxWidth,
          );
        },
      );
    }
    return _buildRow(context, compact: false);
  }

  Widget _buildRow(
    BuildContext context, {
    required bool compact,
    double? rowWidth,
  }) {
    final t = EnjoyThemeTokens.of(context);
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final effectiveOnTap = enabled ? onTap : null;
    final hasChevron = showChevron && effectiveOnTap != null;

    final Widget? leadWidget;
    if (leading != null) {
      leadWidget = SizedBox(
        width: kSettingsRowLeadingSize,
        height: kSettingsRowLeadingSize,
        child: Center(child: leading!),
      );
    } else if (leadingIcon != null) {
      leadWidget = EnjoyIconTile(
        icon: leadingIcon!,
        tone: leadingIconTone ?? EnjoyIconTileTone.neutral,
        size: kSettingsRowLeadingSize,
        enabled: enabled,
      );
    } else {
      leadWidget = null;
    }

    Widget disclosure() {
      return Icon(EnjoyIcons.chevronRightDirectional, size: 15, color: t.ink3);
    }

    double inlineValueBadgeMaxWidth() {
      if (rowWidth == null || !rowWidth.isFinite) {
        return kSettingsRowValueTextMaxWidth;
      }
      final leadingWidth = leadWidget != null
          ? kSettingsRowLeadingSize + kSettingsRowLeadingGap
          : 0.0;
      final chevronWidth = hasChevron ? t.space8 + 15.0 : 0.0;
      final fixedChrome =
          kSettingsRowHorizontalPadding * 2 +
          leadingWidth +
          t.space12 +
          chevronWidth;
      final sharedWidth = math.max(0.0, rowWidth - fixedChrome);
      return (sharedWidth * 0.42).clamp(
        math.min(80.0, sharedWidth),
        kSettingsRowValueTextMaxWidth,
      );
    }

    final accessoryChildren = <Widget>[
      if (valueBadge != null)
        compact
            ? valueBadge!
            : ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: inlineValueBadgeMaxWidth(),
                ),
                child: valueBadge!,
              ),
      ?trailing,
    ];

    final titleStyle = tt.titleMedium?.copyWith(
      fontSize: 14.5,
      fontWeight: FontWeight.w500,
      letterSpacing: enjoyLetterSpacing(context, -0.15),
      color: enabled ? null : cs.onSurface.withValues(alpha: 0.72),
    );

    Widget textColumn() {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: titleStyle,
          ),
          if (subtitle != null && subtitle!.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              subtitle!,
              style: tt.bodySmall?.copyWith(
                color: enabled
                    ? cs.onSurfaceVariant
                    : cs.onSurfaceVariant.withValues(alpha: 0.72),
                height: 1.38,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          if (compact && accessoryChildren.isNotEmpty) ...[
            SizedBox(height: t.space8),
            Wrap(
              spacing: t.space8,
              runSpacing: t.space8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: accessoryChildren,
            ),
          ],
        ],
      );
    }

    final showInlineAccessories = !compact && accessoryChildren.isNotEmpty;

    final body = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 52),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: kSettingsRowHorizontalPadding,
          vertical: t.space12 - 1,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (leadWidget != null) ...[
              leadWidget,
              const SizedBox(width: kSettingsRowLeadingGap),
            ],
            Expanded(child: textColumn()),
            if (showInlineAccessories) ...[
              SizedBox(width: t.space12),
              for (var i = 0; i < accessoryChildren.length; i++) ...[
                if (i > 0) SizedBox(width: t.space8),
                accessoryChildren[i],
              ],
            ],
            if (hasChevron) ...[
              SizedBox(width: showInlineAccessories ? t.space8 : t.space12),
              disclosure(),
            ],
          ],
        ),
      ),
    );

    return EnjoyPressable(
      onTap: effectiveOnTap,
      borderRadius: BorderRadius.circular(t.radiusMd),
      pressedScale: kSettingsRowPressedScale,
      child: body,
    );
  }
}

/// Row width below which the trailing value wraps under the title.
const double kSettingsRowStackBelowWidth = 320;

/// Leading glyph tile edge (icon tile / avatar slot).
const double kSettingsRowLeadingSize = 30;

/// Horizontal padding inside a [SettingsRow].
const double kSettingsRowHorizontalPadding = 16;

/// Gap between the leading tile and the text column.
const double kSettingsRowLeadingGap = 12;

/// Press scale for the grouped settings-row rhythm ([SettingsRow] and rows
/// styled after it).
const double kSettingsRowPressedScale = 0.995;

/// Width cap for a trailing plain-text value (pill labels cap themselves);
/// keeps long values ellipsizing instead of crowding the row title.
const double kSettingsRowValueTextMaxWidth = 148;

/// Thin horizontal divider between two [SettingsRow]s inside the same card.
class SettingsRowDivider extends StatelessWidget {
  const SettingsRowDivider({super.key, this.insetForLeading = true});

  final bool insetForLeading;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);

    return Divider(
      height: 1,
      thickness: 1,
      indent: insetForLeading
          ? kSettingsRowHorizontalPadding +
                kSettingsRowLeadingSize +
                kSettingsRowLeadingGap
          : kSettingsRowHorizontalPadding,
      endIndent: 0,
      color: t.line,
    );
  }
}

/// Compact value/state chip shown at the trailing edge of a [SettingsRow]
/// (e.g. the current language, a sync status, an error indicator).
class SettingsValuePill extends StatelessWidget {
  const SettingsValuePill({
    super.key,
    this.icon,
    required this.label,
    this.foregroundColor,
    this.backgroundColor,
    this.mono = false,
    this.fontWeight,
    this.showStatusDot = false,
    this.maxWidth = kSettingsRowValueTextMaxWidth,
  });

  final IconData? icon;
  final String label;
  final Color? foregroundColor;
  final Color? backgroundColor;
  final bool mono;
  final FontWeight? fontWeight;
  final bool showStatusDot;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final fg = foregroundColor ?? cs.onSurfaceVariant;

    Widget? leading;
    if (icon != null) {
      leading = Icon(icon, size: 16, color: fg);
    } else if (showStatusDot && foregroundColor != null) {
      leading = Container(
        width: 6,
        height: 6,
        decoration: BoxDecoration(
          color: foregroundColor,
          shape: BoxShape.circle,
        ),
      );
    }

    final textStyle = mono
        ? enjoyMonoStyle(
            context,
            size: 13,
            weight: fontWeight ?? FontWeight.w500,
            color: fg,
          )
        : tt.bodyMedium?.copyWith(
            fontSize: 13.5,
            fontWeight: fontWeight ?? FontWeight.w400,
            color: fg,
          );

    Widget content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (leading != null) ...[leading, SizedBox(width: t.space4)],
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: leading != null ? TextAlign.start : TextAlign.end,
            style: textStyle,
          ),
        ),
      ],
    );

    final bg = backgroundColor;
    if (bg != null) {
      content = DecoratedBox(
        decoration: ShapeDecoration(color: bg, shape: const StadiumBorder()),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          child: content,
        ),
      );
    }

    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth, minHeight: 30),
      child: Align(
        alignment: AlignmentDirectional.centerEnd,
        widthFactor: 1,
        child: content,
      ),
    );
  }
}
