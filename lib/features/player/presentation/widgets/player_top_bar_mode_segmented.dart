/// The player top bar's Listen / Echo / Dictate segmented control, shared by
/// the desktop row and the phone bar.
library;

import 'dart:async' show unawaited;

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/interaction/haptics.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_avatar.dart';
import 'package:enjoy_player/core/window/desktop_window.dart';
import 'package:enjoy_player/features/onboarding/domain/onboarding_tip_id.dart';
import 'package:enjoy_player/features/onboarding/presentation/onboarding_target.dart';
import 'package:enjoy_player/features/player/application/player_interactions.dart';
import 'package:enjoy_player/features/player/domain/player_lens.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

bool echoModeShortcutVisible() => isDesktop;

class PlayerTopBarModeSegmented extends ConsumerWidget {
  const PlayerTopBarModeSegmented({
    required this.lens,
    required this.lensesEnabled,
    this.compact = false,
    this.showIcons = true,
    this.showKeycaps = true,
    super.key,
  });

  final PlayerLens lens;

  /// Echo and Dictate need transcript lines; leaving them never does.
  final bool lensesEnabled;

  /// Phone: label-only segments, no keycaps.
  final bool compact;

  /// Desktop hides segment icons below 760px to preserve title space.
  final bool showIcons;

  /// Desktop hides segment keycaps below 900px to preserve title space.
  final bool showKeycaps;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context)!;
    final tt = Theme.of(context).textTheme;
    final light = Theme.of(context).brightness == Brightness.light;
    final icons = !compact && showIcons;
    final keycaps = !compact && showKeycaps && echoModeShortcutVisible();
    final instant = MediaQuery.disableAnimationsOf(context);
    final thumbRadius = compact ? 11.0 : 10.0;
    final selectedIndex = PlayerLens.values.indexOf(lens).clamp(0, 2);

    void select(PlayerLens next) {
      if (next == lens) return;
      Haptics.selection(context);
      unawaited(ref.read(playerInteractionsProvider).selectLens(next));
    }

    Widget option({
      required PlayerLens value,
      required String label,
      required IconData icon,
      required Color selectedFg,
      String? keycap,
      String? tooltip,
    }) {
      final selected = lens == value;
      final enabled = value == PlayerLens.listen || lensesEnabled || selected;
      final fg = selected ? selectedFg : (enabled ? t.ink2 : t.ink3);
      return Tooltip(
        message: tooltip ?? label,
        child: EnjoyPressable(
          key: ValueKey('player-lens-${value.name}'),
          onTap: enabled ? () => select(value) : null,
          borderRadius: BorderRadius.circular(thumbRadius),
          pressedScale: 0.97,
          showHoverWash: !selected,
          selected: selected,
          semanticsLabel: label,
          mouseCursor: selected ? SystemMouseCursors.basic : null,
          child: SizedBox(
            height: compact ? 36 : 34,
            child: Padding(
              padding: EdgeInsetsDirectional.only(
                start: compact ? 11 : 12,
                end: compact ? 11 : (keycap != null && keycaps ? 10 : 14),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icons) ...[
                    Icon(icon, size: 17, color: fg),
                    const SizedBox(width: 7),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tt.labelMedium?.copyWith(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: fg,
                      ),
                    ),
                  ),
                  if (keycap != null && keycaps) ...[
                    const SizedBox(width: 7),
                    EnjoyKeycap(label: keycap),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    }

    final track = Container(
      padding: const EdgeInsets.all(3),
      decoration: ShapeDecoration(
        color: t.sunk,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(compact ? 14 : 13),
          side: BorderSide(color: t.line.withValues(alpha: 0.6)),
        ),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: AnimatedAlign(
              duration: instant ? Duration.zero : t.motionMedium,
              curve: EnjoyThemeTokens.emphasized,
              alignment: AlignmentDirectional(-1 + selectedIndex.toDouble(), 0),
              child: FractionallySizedBox(
                widthFactor: 1 / 3,
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    color: t.raised,
                    shape: RoundedSuperellipseBorder(
                      borderRadius: BorderRadius.circular(thumbRadius),
                      side: BorderSide(
                        color: light
                            ? t.line.withValues(alpha: 0.7)
                            : Colors.white.withValues(alpha: 0.08),
                      ),
                    ),
                    shadows: t.shadowLift,
                  ),
                ),
              ),
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Expanded(
                child: option(
                  value: PlayerLens.listen,
                  label: l10n.playerListenModeTitle,
                  icon: EnjoyIcons.headphones,
                  selectedFg: t.originalInk,
                ),
              ),
              Expanded(
                child: OnboardingTarget(
                  tipId: OnboardingTipId.playerEcho,
                  onTargetAction: lens == PlayerLens.echo || lensesEnabled
                      ? () => select(
                          lens == PlayerLens.echo
                              ? PlayerLens.listen
                              : PlayerLens.echo,
                        )
                      : null,
                  child: option(
                    value: PlayerLens.echo,
                    label: l10n.playerEchoShort,
                    icon: EnjoyIcons.mic,
                    selectedFg: t.youInk,
                    keycap: 'E',
                    tooltip: l10n.hotkeysDescToggleEchoMode,
                  ),
                ),
              ),
              Expanded(
                child: option(
                  value: PlayerLens.dictate,
                  label: l10n.playerDictateShort,
                  icon: EnjoyIcons.pencil,
                  selectedFg: t.youInk,
                  keycap: 'H',
                  tooltip: l10n.hotkeysDescToggleBlurPractice,
                ),
              ),
            ],
          ),
        ],
      ),
    );

    return IntrinsicWidth(child: track);
  }
}
