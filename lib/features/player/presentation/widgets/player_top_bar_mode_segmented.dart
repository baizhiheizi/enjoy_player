/// The player top bar's borderless Listen / Echo / Dictate text tabs with a
/// sliding bottom underline indicator, shared by desktop and phone layouts.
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

const double _kUnderlineWidth = 16;
const double _kUnderlineHeight = 2;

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

  /// Phone: label-only tabs, no keycaps.
  final bool compact;

  /// Desktop hides tab icons below 760px to preserve title space.
  final bool showIcons;

  /// Desktop hides tab keycaps below 900px to preserve title space.
  final bool showKeycaps;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context)!;
    final tt = Theme.of(context).textTheme;
    final icons = !compact && showIcons;
    final keycaps = !compact && showKeycaps && echoModeShortcutVisible();
    final instant = MediaQuery.disableAnimationsOf(context);
    final selectedIndex = PlayerLens.values.indexOf(lens).clamp(0, 2);
    final indicatorColor = lens == PlayerLens.listen ? t.originalInk : t.youInk;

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
      final fg = selected
          ? selectedFg
          : (enabled ? t.ink3 : t.ink3.withValues(alpha: 0.45));
      return Tooltip(
        message: tooltip ?? label,
        child: EnjoyPressable(
          key: ValueKey('player-lens-${value.name}'),
          onTap: enabled ? () => select(value) : null,
          borderRadius: BorderRadius.circular(t.radiusControl),
          pressedScale: 0.97,
          showHoverWash: !selected,
          selected: selected,
          semanticsLabel: label,
          mouseCursor: selected ? SystemMouseCursors.basic : null,
          child: SizedBox(
            height: compact ? 44 : 40,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icons) ...[
                    Icon(icon, size: 16, color: fg),
                    const SizedBox(width: 6),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.fade,
                      style: tt.labelMedium?.copyWith(
                        fontSize: compact ? 13.5 : 14,
                        fontWeight: selected
                            ? FontWeight.w600
                            : FontWeight.w500,
                        color: fg,
                      ),
                    ),
                  ),
                  if (keycap != null && keycaps) ...[
                    const SizedBox(width: 6),
                    EnjoyKeycap(label: keycap),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    }

    return IntrinsicWidth(
      child: Stack(
        children: [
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
          PositionedDirectional(
            start: 0,
            end: 0,
            bottom: compact ? 6 : 4,
            child: IgnorePointer(
              child: AnimatedAlign(
                duration: instant ? Duration.zero : t.motionMedium,
                curve: EnjoyThemeTokens.emphasized,
                alignment: AlignmentDirectional(
                  -1 + selectedIndex.toDouble(),
                  0,
                ),
                child: FractionallySizedBox(
                  widthFactor: 1 / 3,
                  child: Center(
                    child: AnimatedContainer(
                      duration: instant ? Duration.zero : t.motionFast,
                      width: _kUnderlineWidth,
                      height: _kUnderlineHeight,
                      decoration: BoxDecoration(
                        color: indicatorColor,
                        borderRadius: BorderRadius.circular(
                          _kUnderlineHeight / 2,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
