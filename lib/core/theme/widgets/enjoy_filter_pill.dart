/// Paper filter pill: the shared chrome for the toolbar filter controls.
///
/// The credits usage filters and the vocabulary board's status / language
/// menus were hand-rolled copies of the same pill — a paper plate with a
/// line border at radius 11, a label, and a chevron. Duplicated chrome
/// drifts, so both render this primitive (ADR-0018).
///
/// The Duet boards draw the same pill twice: `Credits.dc.html`'s `.e-field`
/// (38px tall) and `Vocabulary.dc.html`'s `.e-chip` (36px tall). Both are
/// 13.5px labels at radius 11 on paper with a line border, so the height is
/// the only difference and [EnjoyFilterPill.height] carries it.
library;

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:material_ui/material_ui.dart';

/// The Duet paper-plate radius of a filter pill.
const double kEnjoyFilterPillRadius = 11;

/// The Duet paper-plate height of a filter pill (`Credits.dc.html`'s
/// `.e-field`; the vocabulary board's `.e-chip` is 36px).
const double kEnjoyFilterPillHeight = 38;

/// The Duet filter-pill label size, shared by both boards.
const double kEnjoyFilterPillLabelSize = 13.5;

/// A tappable paper pill: a label and an optional mono value.
class EnjoyFilterPill extends StatelessWidget {
  const EnjoyFilterPill({
    super.key,
    required this.label,
    required this.onTap,
    this.value,
    this.active = false,
    this.height = kEnjoyFilterPillHeight,
  });

  /// The field name ("Start date").
  final String label;

  /// The picked value, shown in mono after the label.
  final String? value;

  /// Whether an active non-default filter is set on this control.
  final bool active;

  final VoidCallback onTap;

  final double height;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    return EnjoyPressable(
      onTap: onTap,
      borderRadius: BorderRadius.circular(kEnjoyFilterPillRadius),
      child: _PillChrome(
        height: height,
        active: active,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: tt.labelMedium?.copyWith(
                  fontSize: kEnjoyFilterPillLabelSize,
                  color: active ? t.brandInk : t.ink3,
                ),
              ),
            ),
            if (value != null && value!.isNotEmpty) ...[
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  value!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: enjoyMonoStyle(
                    context,
                    size: 13,
                    color: active ? t.brandInk : t.ink,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A paper pill that opens a menu of filter choices.
class EnjoyFilterMenu<T> extends StatefulWidget {
  const EnjoyFilterMenu({
    super.key,
    required this.label,
    required this.value,
    required this.entries,
    required this.onChanged,
    this.formatLabel,
    this.active = false,
    this.height = kEnjoyFilterPillHeight,
  });

  /// The filter name ("Service", "Status").
  final String label;

  /// The current selection; matches one of [entries].
  final T value;

  /// The selectable choices, in display order.
  final List<(T, String)> entries;

  final ValueChanged<T> onChanged;

  /// Formats the pill's text. Defaults to `label` and the current entry
  /// separated by two spaces.
  final String Function(String label, String current)? formatLabel;

  /// Whether an active non-default filter is set on this menu.
  final bool active;

  final double height;

  @override
  State<EnjoyFilterMenu<T>> createState() => _EnjoyFilterMenuState<T>();
}

class _EnjoyFilterMenuState<T> extends State<EnjoyFilterMenu<T>> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final instant = MediaQuery.disableAnimationsOf(context);
    final current = widget.entries
        .firstWhere(
          (e) => e.$1 == widget.value,
          orElse: () => widget.entries.first,
        )
        .$2;
    final light = Theme.of(context).brightness == Brightness.light;
    final labelColor = widget.active ? t.brandInk : t.ink3;
    final valueColor = widget.active ? t.brandInk : t.ink;

    return MenuAnchor(
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(t.raised),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        elevation: const WidgetStatePropertyAll(6),
        shadowColor: WidgetStatePropertyAll(
          Colors.black.withValues(alpha: light ? 0.14 : 0.45),
        ),
        shape: WidgetStatePropertyAll(
          RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(t.radiusCard - 2),
            side: BorderSide(color: t.line),
          ),
        ),
        padding: WidgetStatePropertyAll(EdgeInsets.all(t.space4 + 2)),
      ),
      onOpen: () {
        if (mounted) setState(() => _open = true);
      },
      onClose: () {
        if (mounted) setState(() => _open = false);
      },
      menuChildren: [
        for (final entry in widget.entries)
          MenuItemButton(
            onPressed: () => widget.onChanged(entry.$1),
            trailingIcon: entry.$1 == widget.value
                ? Icon(EnjoyIcons.check, size: 15, color: t.brandInk)
                : null,
            child: Text(entry.$2),
          ),
      ],
      builder: (context, controller, _) => EnjoyPressable(
        onTap: () => controller.isOpen ? controller.close() : controller.open(),
        borderRadius: BorderRadius.circular(kEnjoyFilterPillRadius),
        child: _PillChrome(
          height: widget.height,
          open: _open,
          active: widget.active,
          padding: const EdgeInsetsDirectional.only(
            start: 12,
            end: 9,
            top: 6,
            bottom: 6,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: widget.formatLabel != null
                    ? Text(
                        widget.formatLabel!(widget.label, current),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tt.labelMedium?.copyWith(
                          fontSize: kEnjoyFilterPillLabelSize,
                          fontWeight: FontWeight.w600,
                          color: valueColor,
                        ),
                      )
                    : Text.rich(
                        TextSpan(
                          style: tt.labelMedium?.copyWith(
                            fontSize: kEnjoyFilterPillLabelSize,
                          ),
                          children: [
                            TextSpan(
                              text: widget.label,
                              style: TextStyle(
                                fontWeight: FontWeight.w500,
                                color: labelColor,
                              ),
                            ),
                            const TextSpan(text: '  '),
                            TextSpan(
                              text: current,
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: valueColor,
                              ),
                            ),
                          ],
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
              ),
              const SizedBox(width: 6),
              AnimatedRotation(
                turns: _open ? 0.5 : 0,
                duration: instant ? Duration.zero : t.motionFast,
                curve: EnjoyThemeTokens.ease,
                child: Icon(
                  EnjoyIcons.chevronDown,
                  size: 14,
                  color: widget.active ? t.brandInk : t.ink3,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PillChrome extends StatelessWidget {
  const _PillChrome({
    required this.height,
    required this.padding,
    required this.child,
    this.open = false,
    this.active = false,
  });

  final double height;
  final EdgeInsetsGeometry padding;
  final Widget child;
  final bool open;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final light = Theme.of(context).brightness == Brightness.light;
    final borderSide = open
        ? BorderSide(color: t.original, width: 1.5)
        : active
        ? BorderSide(color: t.brandInk.withValues(alpha: 0.35))
        : BorderSide(color: t.line);
    return Container(
      constraints: BoxConstraints(minHeight: height),
      padding: padding,
      decoration: ShapeDecoration(
        color: active ? t.brandSoft : t.paper,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(kEnjoyFilterPillRadius),
          side: borderSide,
        ),
        shadows: light && !active ? t.shadowLift : const [],
      ),
      child: child,
    );
  }
}
