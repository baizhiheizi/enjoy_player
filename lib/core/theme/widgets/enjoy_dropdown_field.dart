/// Duet labeled field wrapper and custom dropdown trigger + raised menu.
library;

import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/interaction/haptics.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';

class EnjoyLabeledField extends StatelessWidget {
  const EnjoyLabeledField({
    super.key,
    required this.label,
    required this.child,
    this.helperText,
  });

  final String label;
  final Widget child;
  final String? helperText;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: tt.labelMedium?.copyWith(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: t.ink2,
          ),
        ),
        const SizedBox(height: 6),
        child,
        if (helperText != null && helperText!.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            helperText!,
            style: tt.bodySmall?.copyWith(
              fontSize: 12.5,
              color: t.ink3,
              height: 1.35,
            ),
          ),
        ],
      ],
    );
  }
}

class EnjoyDropdownField<T> extends StatefulWidget {
  const EnjoyDropdownField({
    super.key,
    this.label,
    this.helperText,
    this.hint,
    required this.value,
    required this.items,
    required this.onChanged,
    this.enabled = true,
    this.compact = false,
  });

  final String? label;
  final String? helperText;
  final String? hint;
  final T? value;
  final List<(T, String)> items;
  final ValueChanged<T>? onChanged;
  final bool enabled;
  final bool compact;

  @override
  State<EnjoyDropdownField<T>> createState() => _EnjoyDropdownFieldState<T>();
}

class _EnjoyDropdownFieldState<T> extends State<EnjoyDropdownField<T>> {
  final MenuController _controller = MenuController();
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final light = Theme.of(context).brightness == Brightness.light;
    final active = widget.enabled && widget.onChanged != null;
    final height = widget.compact ? 38.0 : 44.0;
    final radius = BorderRadius.circular(t.radiusControl);

    String? selectedLabel;
    for (final item in widget.items) {
      if (item.$1 == widget.value) {
        selectedLabel = item.$2;
        break;
      }
    }

    final display = selectedLabel ?? widget.hint ?? '';
    final isPlaceholder = selectedLabel == null;
    final instant = MediaQuery.disableAnimationsOf(context);

    final field = LayoutBuilder(
      builder: (context, constraints) {
        final menuMinWidth = constraints.hasBoundedWidth
            ? constraints.maxWidth
            : 180.0;
        return MenuAnchor(
          controller: _controller,
          onOpen: () {
            if (mounted) setState(() => _open = true);
          },
          onClose: () {
            if (mounted) setState(() => _open = false);
          },
          style: MenuStyle(
            backgroundColor: WidgetStatePropertyAll(t.raised),
            surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
            elevation: const WidgetStatePropertyAll(8),
            shadowColor: WidgetStatePropertyAll(
              Colors.black.withValues(alpha: light ? 0.14 : 0.45),
            ),
            shape: WidgetStatePropertyAll(
              RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(t.radiusCard - 2),
                side: BorderSide(color: t.line),
              ),
            ),
            padding: const WidgetStatePropertyAll(EdgeInsets.all(6)),
            minimumSize: WidgetStatePropertyAll(Size(menuMinWidth, 0)),
          ),
          menuChildren: [
            for (final item in widget.items)
              MenuItemButton(
                style: ButtonStyle(
                  shape: WidgetStatePropertyAll(
                    RoundedSuperellipseBorder(
                      borderRadius: BorderRadius.circular(t.radiusSm),
                    ),
                  ),
                  padding: const WidgetStatePropertyAll(
                    EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  ),
                  minimumSize: WidgetStatePropertyAll(
                    Size(menuMinWidth - 12, 36),
                  ),
                  backgroundColor: WidgetStateProperty.resolveWith((s) {
                    if (s.contains(WidgetState.hovered)) {
                      return t.sunk;
                    }
                    return item.$1 == widget.value
                        ? t.sunk.withValues(alpha: 0.65)
                        : Colors.transparent;
                  }),
                ),
                onPressed: () {
                  Haptics.selection(context);
                  widget.onChanged?.call(item.$1);
                },
                trailingIcon: item.$1 == widget.value
                    ? Icon(EnjoyIcons.check, size: 16, color: t.brandInk)
                    : null,
                child: Text(
                  item.$2,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tt.bodyMedium?.copyWith(
                    fontSize: 14,
                    fontWeight: item.$1 == widget.value
                        ? FontWeight.w600
                        : FontWeight.w400,
                    color: t.ink,
                  ),
                ),
              ),
          ],
          builder: (context, controller, _) {
            return EnjoyPressable(
              onTap: active
                  ? () {
                      if (controller.isOpen) {
                        controller.close();
                      } else {
                        controller.open();
                      }
                    }
                  : null,
              borderRadius: radius,
              pressedScale: 0.995,
              washColor: t.sunk,
              child: AnimatedContainer(
                duration: instant ? Duration.zero : t.motionFast,
                constraints: BoxConstraints(minHeight: height),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                decoration: ShapeDecoration(
                  color: active ? t.paper : t.sunk.withValues(alpha: 0.7),
                  shape: RoundedSuperellipseBorder(
                    borderRadius: radius,
                    side: BorderSide(
                      color: _open ? t.original : t.line,
                      width: _open ? 1.5 : 1,
                    ),
                  ),
                  shadows: active && light ? t.shadowLift : const [],
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        display,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tt.bodyMedium?.copyWith(
                          fontSize: 14.5,
                          color: !active
                              ? t.ink3
                              : isPlaceholder
                              ? t.ink3
                              : t.ink,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    AnimatedRotation(
                      turns: _open ? 0.5 : 0,
                      duration: instant ? Duration.zero : t.motionFast,
                      curve: EnjoyThemeTokens.ease,
                      child: Icon(
                        EnjoyIcons.chevronDown,
                        size: 16,
                        color: active ? t.ink2 : t.ink3,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    if (widget.label == null && widget.helperText == null) return field;
    return EnjoyLabeledField(
      label: widget.label ?? '',
      helperText: widget.helperText,
      child: field,
    );
  }
}
