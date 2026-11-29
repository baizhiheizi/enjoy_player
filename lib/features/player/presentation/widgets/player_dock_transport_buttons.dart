/// Transport action buttons for the Duet player dock (ADR-0093).
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart' hide RepeatMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/features/player/application/player_preferences_provider.dart';
import 'package:enjoy_player/features/player/domain/player_settings.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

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
    super.key,
  });

  final IconData icon;
  final String tooltip;
  final Future<void> Function() onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    return IconButton(
      tooltip: tooltip,
      onPressed: enabled ? () => unawaited(onTap()) : null,
      icon: Icon(icon, size: 22),
      color: t.ink2,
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
    final size = phone ? t.playButtonSizePhone : t.playButtonSize;
    return EnjoyPressable(
      onTap: buffering ? null : onToggle,
      borderRadius: BorderRadius.circular(size / 2),
      pressedScale: 0.94,
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: ShapeDecoration(
          gradient: t.brand,
          shape: const CircleBorder(),
          shadows: t.shadowBrandButton,
        ),
        child: Icon(
          playing ? EnjoyIcons.pause : EnjoyIcons.play,
          size: size * 0.4,
          color: Colors.white,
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
    final label = switch (mode) {
      RepeatMode.none => l10n.playerRepeatOff,
      RepeatMode.single => l10n.playerRepeatItem,
      RepeatMode.segment => l10n.playerRepeatLoop,
    };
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
          width: 40,
          height: 40,
          decoration: ShapeDecoration(
            color: on ? t.originalSoft : Colors.transparent,
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(t.radiusControl),
            ),
          ),
          child: Icon(
            EnjoyIcons.repeat,
            size: 20,
            color: on ? t.originalInk : t.ink2,
          ),
        ),
      ),
    );
  }
}

/// The `1.0×` speed control: a 54 px mono icon button that opens the
/// playback-rate sheet.
class DockSpeedButton extends StatelessWidget {
  const DockSpeedButton({required this.rate, required this.onOpen, super.key});

  final double rate;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context)!;
    return Tooltip(
      message: l10n.speed,
      child: EnjoyPressable(
        key: const ValueKey('dock-speed'),
        onTap: onOpen,
        borderRadius: BorderRadius.circular(t.radiusControl),
        washColor: t.sunk,
        child: SizedBox(
          width: 54,
          height: 40,
          child: Center(
            child: Text(
              l10n.playbackRateTimes(formatRateCore(rate)),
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
    );
  }
}
