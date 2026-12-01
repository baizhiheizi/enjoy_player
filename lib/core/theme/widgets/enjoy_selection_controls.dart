/// Duet checkbox and radio dot replacing stock Material selection controls.
library;

import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/interaction/haptics.dart';
import 'package:enjoy_player/core/interaction/mouse_tracker_safe.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';

class EnjoyCheckbox extends StatefulWidget {
  const EnjoyCheckbox({
    super.key,
    required this.value,
    required this.onChanged,
    this.size = 18,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;
  final double size;

  @override
  State<EnjoyCheckbox> createState() => _EnjoyCheckboxState();
}

class _EnjoyCheckboxState extends State<EnjoyCheckbox> {
  bool _hovered = false;
  bool _pressed = false;
  bool _focused = false;

  bool get _enabled => widget.onChanged != null;

  void _toggle() {
    final cb = widget.onChanged;
    if (cb == null) return;
    Haptics.selection(context);
    cb(!widget.value);
  }

  void _setHovered(bool v) {
    runOutsideMouseTrackerIfMounted(() => mounted, () {
      if (_hovered == v) return;
      setState(() => _hovered = v);
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final instant = MediaQuery.disableAnimationsOf(context);
    final duration = instant ? Duration.zero : t.motionFast;

    final fill = widget.value
        ? (_enabled ? t.brandInk : t.brandInk.withValues(alpha: 0.42))
        : (_enabled ? t.paper : t.sunk);
    final borderColor = _focused
        ? t.brandInk
        : widget.value
        ? Colors.transparent
        : (_hovered && _enabled ? t.ink3 : t.line);

    final box = AnimatedScale(
      scale: _pressed && _enabled && !instant ? 0.92 : 1,
      duration: duration,
      curve: EnjoyThemeTokens.ease,
      child: AnimatedContainer(
        duration: duration,
        curve: EnjoyThemeTokens.ease,
        width: widget.size,
        height: widget.size,
        decoration: ShapeDecoration(
          color: fill,
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(5),
            side: BorderSide(
              color: borderColor,
              width: _focused ? t.focusRingWidth : 1.5,
            ),
          ),
        ),
        child: AnimatedOpacity(
          opacity: widget.value ? 1 : 0,
          duration: duration,
          child: Center(
            child: Icon(
              EnjoyIcons.check,
              size: widget.size * 0.67,
              color: Colors.white,
            ),
          ),
        ),
      ),
    );

    return Semantics(
      checked: widget.value,
      enabled: _enabled,
      child: FocusableActionDetector(
        enabled: _enabled,
        mouseCursor: _enabled
            ? SystemMouseCursors.click
            : SystemMouseCursors.basic,
        onShowHoverHighlight: _setHovered,
        onShowFocusHighlight: (v) {
          if (_focused != v) setState(() => _focused = v);
        },
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              _toggle();
              return null;
            },
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: _enabled ? (_) => setState(() => _pressed = true) : null,
          onTapUp: _enabled ? (_) => setState(() => _pressed = false) : null,
          onTapCancel: _enabled ? () => setState(() => _pressed = false) : null,
          onTap: _enabled ? _toggle : null,
          child: box,
        ),
      ),
    );
  }
}

class EnjoyRadioDot extends StatelessWidget {
  const EnjoyRadioDot({
    super.key,
    required this.selected,
    this.enabled = true,
    this.size = 18,
  });

  final bool selected;
  final bool enabled;
  final double size;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final instant = MediaQuery.disableAnimationsOf(context);
    final duration = instant ? Duration.zero : t.motionFast;

    final borderColor = !enabled
        ? t.line
        : selected
        ? t.brandInk
        : t.ink3.withValues(alpha: 0.55);

    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      enabled: enabled,
      child: AnimatedContainer(
        duration: duration,
        curve: EnjoyThemeTokens.ease,
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: enabled ? t.paper : t.sunk,
          border: Border.all(color: borderColor, width: 1.5),
        ),
        child: Center(
          child: AnimatedScale(
            scale: selected ? 1 : 0,
            duration: duration,
            curve: EnjoyThemeTokens.emphasized,
            child: Container(
              width: size * 0.44,
              height: size * 0.44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: enabled ? t.brandInk : t.ink3,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
