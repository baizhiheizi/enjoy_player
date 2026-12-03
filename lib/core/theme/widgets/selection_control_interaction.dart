import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/interaction/haptics.dart';
import 'package:enjoy_player/core/interaction/mouse_tracker_safe.dart';

class SelectionControlInteraction extends StatefulWidget {
  const SelectionControlInteraction({
    super.key,
    required this.value,
    required this.onChanged,
    required this.builder,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;
  final Widget Function(
    BuildContext context,
    bool enabled,
    bool hovered,
    bool pressed,
    bool focused,
  )
  builder;

  @override
  State<SelectionControlInteraction> createState() =>
      _SelectionControlInteractionState();
}

class _SelectionControlInteractionState
    extends State<SelectionControlInteraction> {
  bool _hovered = false;
  bool _pressed = false;
  bool _focused = false;

  void _toggle() {
    final onChanged = widget.onChanged;
    if (onChanged == null) return;
    Haptics.selection(context);
    onChanged(!widget.value);
  }

  void _setHovered(bool hovered) {
    runOutsideMouseTrackerIfMounted(() => mounted, () {
      if (_hovered == hovered) return;
      setState(() => _hovered = hovered);
    });
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onChanged != null;
    return FocusableActionDetector(
      enabled: enabled,
      mouseCursor: enabled
          ? SystemMouseCursors.click
          : SystemMouseCursors.basic,
      onShowHoverHighlight: _setHovered,
      onShowFocusHighlight: (focused) {
        if (_focused != focused) setState(() => _focused = focused);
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
        onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
        onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
        onTapCancel: enabled ? () => setState(() => _pressed = false) : null,
        onTap: enabled ? _toggle : null,
        child: widget.builder(context, enabled, _hovered, _pressed, _focused),
      ),
    );
  }
}
