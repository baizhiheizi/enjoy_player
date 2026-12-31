/// Duet pill toggle switch replacing stock [Switch.adaptive].
library;

import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/selection_control_interaction.dart';
import 'package:material_ui/material_ui.dart';

class EnjoySwitch extends StatelessWidget {
  const EnjoySwitch({super.key, required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      toggled: value,
      enabled: onChanged != null,
      child: SelectionControlInteraction(
        value: value,
        onChanged: onChanged,
        builder: _buildControl,
      ),
    );
  }

  Widget _buildControl(
    BuildContext context,
    bool enabled,
    bool hovered,
    bool pressed,
    bool focused,
  ) {
    final t = EnjoyThemeTokens.of(context);
    final instant = MediaQuery.disableAnimationsOf(context);
    final duration = instant ? Duration.zero : t.motionFast;

    final trackColor = value
        ? (enabled ? t.original : t.original.withValues(alpha: 0.42))
        : (enabled ? t.sunk : t.sunk.withValues(alpha: 0.6));

    final borderColor = value
        ? Colors.transparent
        : (hovered && enabled ? t.ink3.withValues(alpha: 0.5) : t.line);

    final thumbWidth = pressed && enabled && !instant ? 21.0 : 18.0;

    final track = AnimatedContainer(
      duration: duration,
      curve: EnjoyThemeTokens.emphasized,
      width: 40,
      height: 24,
      padding: const EdgeInsets.all(2.5),
      decoration: ShapeDecoration(
        color: trackColor,
        shape: StadiumBorder(
          side: focused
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
        alignment: value
            ? AlignmentDirectional.centerEnd
            : AlignmentDirectional.centerStart,
        child: AnimatedContainer(
          duration: duration,
          curve: Curves.easeOut,
          width: thumbWidth,
          height: 18,
          decoration: ShapeDecoration(
            color: enabled ? Colors.white : Colors.white.withValues(alpha: 0.8),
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

    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
      child: Center(widthFactor: 1, heightFactor: 1, child: track),
    );
  }
}
