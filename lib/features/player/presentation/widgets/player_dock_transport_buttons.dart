/// Transport action buttons for the Duet player dock (ADR-0093).
library;

import 'dart:async';

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/features/player/application/player_preferences_provider.dart';
import 'package:enjoy_player/features/player/domain/player_settings.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide RepeatMode;

String formatRateCore(double rate) {
  final x = (rate * 100).round() / 100;
  final s = x.toStringAsFixed(2);
  final last = s.length - 1;
  if (last >= 2 &&
      s.codeUnitAt(last) == 0x30 &&
      s.codeUnitAt(last - 2) == 0x2E) {
    final digit = s.codeUnitAt(last - 1);
    if (digit >= 0x30 && digit <= 0x39) return s.substring(0, last);
  }
  return s;
}

/// Plain icon button used by the Listen and Echo transport rows.
class DockIconButton extends StatelessWidget {
  const DockIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.enabled = true,
    this.width = 44,
    this.height = 44,
    super.key,
  });

  final IconData icon;
  final String tooltip;
  final Future<void> Function() onTap;
  final bool enabled;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    return Tooltip(
      message: tooltip,
      child: EnjoyPressable(
        onTap: enabled ? () => unawaited(onTap()) : null,
        borderRadius: BorderRadius.circular(t.radiusControl),
        pressedScale: 0.94,
        washColor: t.sunk,
        semanticsLabel: tooltip,
        child: SizedBox(
          width: width,
          height: height,
          child: Center(
            child: Icon(
              icon,
              size: 22,
              color: enabled ? t.ink2 : t.ink3.withValues(alpha: 0.45),
            ),
          ),
        ),
      ),
    );
  }
}

/// Brand-gradient play / pause button.
class DockPlayButton extends StatelessWidget {
  const DockPlayButton({
    required this.playing,
    required this.buffering,
    required this.phone,
    required this.onToggle,
    super.key,
  });

  final bool playing;
  final bool buffering;
  final bool phone;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context)!;
    final size = phone ? t.playButtonSizePhone : t.playButtonSize;
    final label = playing ? l10n.pause : l10n.play;
    return Tooltip(
      message: label,
      child: EnjoyPressable(
        onTap: buffering ? null : onToggle,
        shape: const CircleBorder(),
        pressedScale: 0.94,
        semanticsLabel: label,
        child: Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: ShapeDecoration(
            gradient: t.brand,
            shape: const CircleBorder(),
            shadows: t.shadowBrandButton,
          ),
          child: buffering
              ? const LoadingIcon(size: 20, color: Colors.white)
              : Icon(
                  playing ? EnjoyIcons.pause : EnjoyIcons.play,
                  size: phone ? 20 : size * 0.4,
                  color: Colors.white,
                ),
        ),
      ),
    );
  }
}

/// Cycles the repeat setting: off → this item → the echo loop → off (R1).
class DockRepeatButton extends ConsumerWidget {
  const DockRepeatButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context)!;
    final mode = ref.watch(
      playerPreferencesCtrlProvider.select((p) => p.repeatMode),
    );
    final on = mode != RepeatMode.none;
    final isLoop = mode == RepeatMode.segment;
    final isSingle = mode == RepeatMode.single;
    final label = switch (mode) {
      RepeatMode.none => l10n.playerRepeatOff,
      RepeatMode.single => l10n.playerRepeatItem,
      RepeatMode.segment => l10n.playerRepeatLoop,
    };
    final bg = isLoop
        ? t.youSoft
        : isSingle
        ? t.originalSoft
        : Colors.transparent;
    final fg = isLoop
        ? t.youInk
        : isSingle
        ? t.originalInk
        : t.ink2;
    return Tooltip(
      message: label,
      child: EnjoyPressable(
        key: const ValueKey('dock-repeat'),
        onTap: () => ref
            .read(playerPreferencesCtrlProvider.notifier)
            .setRepeatMode(switch (mode) {
              RepeatMode.none => RepeatMode.single,
              RepeatMode.single => RepeatMode.segment,
              RepeatMode.segment => RepeatMode.none,
            }),
        borderRadius: BorderRadius.circular(t.radiusControl),
        washColor: t.sunk,
        selected: on,
        semanticsLabel: label,
        child: Container(
          width: 44,
          height: 44,
          decoration: ShapeDecoration(
            color: bg,
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(t.radiusControl),
              side: isLoop
                  ? BorderSide(color: t.youLine)
                  : isSingle
                  ? BorderSide(color: t.originalLine)
                  : BorderSide.none,
            ),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Icon(EnjoyIcons.repeat, size: 20, color: fg),
              if (isSingle)
                PositionedDirectional(
                  top: 5,
                  end: 6,
                  child: Text(
                    '1',
                    style: enjoyMonoStyle(
                      context,
                      size: 9.5,
                      weight: FontWeight.w600,
                      color: t.originalInk,
                      height: 1,
                    ),
                  ),
                ),
              if (isLoop)
                PositionedDirectional(
                  bottom: 6,
                  child: Container(
                    width: 5,
                    height: 5,
                    decoration: BoxDecoration(
                      color: t.you,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The `1.0×` speed control: a mono button that opens the playback-rate sheet.
class DockSpeedButton extends StatelessWidget {
  const DockSpeedButton({required this.rate, required this.onOpen, super.key});

  final double rate;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context)!;
    final label = l10n.playbackRateTimes(formatRateCore(rate));
    return Tooltip(
      message: l10n.speed,
      child: EnjoyPressable(
        key: const ValueKey('dock-speed'),
        onTap: onOpen,
        borderRadius: BorderRadius.circular(t.radiusControl),
        washColor: t.sunk,
        semanticsLabel: '${l10n.speed} $label',
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 44),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Center(
              child: Text(
                label,
                style: enjoyMonoStyle(
                  context,
                  size: 13,
                  weight: FontWeight.w600,
                  color: t.ink2,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
