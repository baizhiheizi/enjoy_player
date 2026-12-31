/// Dismissible floating pill over the transcript while Dictate hides text.
library;

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/window/desktop_window.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

export 'package:enjoy_player/features/transcript/application/dictate_hint_dismissed_provider.dart';

class DictateHintPill extends StatelessWidget {
  const DictateHintPill({this.onDismiss, super.key});

  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context)!;
    final label = isDesktop
        ? l10n.playerDictateHintHover
        : l10n.playerDictateHintHold;

    return Semantics(
      button: onDismiss != null,
      label: onDismiss != null
          ? '$label. ${l10n.playerDictateHintDismiss}'
          : label,
      child: Tooltip(
        message: onDismiss != null ? l10n.playerDictateHintDismiss : label,
        child: EnjoyPressable(
          key: const ValueKey('dictate-hint-pill'),
          onTap: onDismiss,
          borderRadius: BorderRadius.circular(t.radiusFull),
          pressedScale: 0.97,
          washColor: t.sunk,
          child: Container(
            height: 32,
            padding: const EdgeInsetsDirectional.fromSTEB(12, 0, 10, 0),
            decoration: ShapeDecoration(
              color: t.raised,
              shape: StadiumBorder(side: BorderSide(color: t.line)),
              shadows: t.shadowFloat,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(EnjoyIcons.eyeOff, size: 14, color: t.ink2),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: t.ink2,
                    ),
                  ),
                ),
                if (onDismiss != null) ...[
                  const SizedBox(width: 6),
                  Icon(EnjoyIcons.close, size: 13, color: t.ink3),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
