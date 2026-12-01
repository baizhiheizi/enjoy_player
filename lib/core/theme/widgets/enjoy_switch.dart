/// Duet pill toggle switch replacing stock [Switch.adaptive].
library;

import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/interaction/haptics.dart';
import 'package:enjoy_player/core/interaction/mouse_tracker_safe.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';

class EnjoySwitch extends StatefulWidget {
  const EnjoySwitch({super.key, required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  State<EnjoySwitch> createState() => _EnjoySwitchState();
}

class _EnjoySwitchState extends State<EnjoySwitch> {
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

    final trackColor = widget.value
        ? (_enabled ? t.original : t.original.withValues(alpha: 0.42))
        : (_enabled ? t.sunk : t.sunk.withValues(alpha: 0.6));

    final borderColor = widget.value
        ? Colors.transparent
        : (_hovered && _enabled ? t.ink3.withValues(alpha: 0.5) : t.line);

    final thumbWidth = _pressed && _enabled && !instant ? 21.0 : 18.0;

    final track = AnimatedContainer(
      duration: duration,
      curve: EnjoyThemeTokens.emphasized,
      width: 40,
      height: 24,
      padding: const EdgeInsets.all(2.5),
      decoration: ShapeDecoration(
        color: trackColor,
        shape: StadiumBorder(
          side: _focused
              ? BorderSide(
                  color: t.brandInk.withValues(alpha: 0.85),
                  width: t.focusRingWidth,
                )
              : BorderSide(color: borderColor),
        ),
      ),
      child: AnimatedAlign(
        duration: duration,
        curve: EnjoyThemeTokens.emphasized,
        alignment: widget.value ? Alignment.centerRight : Alignment.centerLeft,
        child: AnimatedContainer(
          duration: duration,
          curve: Curves.easeOut,
          width: thumbWidth,
          height: 18,
          decoration: ShapeDecoration(
            color: _enabled
                ? Colors.white
                : Colors.white.withValues(alpha: 0.8),
            shape: const StadiumBorder(),
            shadows: const [
              BoxShadow(
                color: Color.fromRGBO(18, 20, 26, 0.16),
                blurRadius: 3,
                offset: Offset(0, 1),
              ),
            ],
          ),
        ),
      ),
    );

    return Semantics(
      toggled: widget.value,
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
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: track,
          ),
        ),
      ),
    );
  }
}
