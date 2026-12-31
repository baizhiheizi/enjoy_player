/// Duet checkbox and radio dot replacing stock Material selection controls.
library;

import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/selection_control_interaction.dart';
import 'package:material_ui/material_ui.dart';

class EnjoyCheckbox extends StatelessWidget {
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
  Widget build(BuildContext context) {
    return Semantics(
      checked: value,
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
    final cs = Theme.of(context).colorScheme;
    final instant = MediaQuery.disableAnimationsOf(context);
    final duration = instant ? Duration.zero : t.motionFast;

    final fill = value
        ? (enabled ? t.brandInk : t.brandInk.withValues(alpha: 0.42))
        : (enabled ? t.paper : t.sunk);
    final borderColor = focused
        ? t.brandInk
        : value
        ? Colors.transparent
        : (hovered && enabled ? t.ink3 : t.line);

    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
      child: Center(
        widthFactor: 1,
        heightFactor: 1,
        child: AnimatedScale(
          scale: pressed && enabled && !instant ? 0.92 : 1,
          duration: duration,
          curve: EnjoyThemeTokens.ease,
          child: AnimatedContainer(
            duration: duration,
            curve: EnjoyThemeTokens.ease,
            width: size,
            height: size,
            decoration: ShapeDecoration(
              color: fill,
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(5),
                side: BorderSide(
                  color: borderColor,
                  width: focused ? t.focusRingWidth : 1.5,
                ),
              ),
            ),
            child: AnimatedOpacity(
              opacity: value ? 1 : 0,
              duration: duration,
              child: Center(
                child: Icon(
                  EnjoyIcons.check,
                  size: size * 0.67,
                  color: cs.onPrimary,
                ),
              ),
            ),
          ),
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
