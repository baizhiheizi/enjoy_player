/// Recording-mode controls row for the Duet player dock (ADR-0093).
library;

import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_avatar.dart';
import 'package:enjoy_player/core/window/desktop_window.dart';
import 'package:enjoy_player/features/player/presentation/widgets/dock_pill.dart';
import 'package:enjoy_player/features/player/presentation/widgets/player_dock_readout.dart';
import 'package:enjoy_player/features/player/presentation/widgets/player_dock_record_controls.dart';
import 'package:enjoy_player/features/player/presentation/widgets/player_dock_transport_buttons.dart';
import 'package:enjoy_player/features/player/presentation/widgets/transport/transport_volume_button.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

/// Cancel pill (with the desktop `Esc` keycap) and the stop button.
class DockRecordingControls extends StatelessWidget {
  const DockRecordingControls({
    super.key,
    required this.mediaId,
    required this.phone,
    required this.showLineMeta,
    required this.playbackRate,
    required this.onSpeed,
    required this.onCancel,
    required this.onStop,
  });

  final String mediaId;
  final bool phone;
  final bool showLineMeta;
  final double playbackRate;
  final VoidCallback onSpeed;
  final VoidCallback onCancel;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context)!;
    final stopSize = phone ? 48.0 : 62.0;
    final group = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(width: 40),
        DockPillGroup(
          phone: phone,
          children: [
            DockPill(
              icon: EnjoyIcons.close,
              label: l10n.asrLongMediaConfirmCancel,
              chipColor: t.sunk,
              inkColor: t.ink2,
              tooltip: l10n.asrLongMediaConfirmCancel,
              onTap: onCancel,
              width: isDesktop ? t.originalPillWidth : null,
              height: phone ? 48.0 : t.originalPillHeight,
              trailing: isDesktop
                  ? const [SizedBox(width: 6), EnjoyKeycap(label: 'Esc')]
                  : const [],
            ),
            Tooltip(
              message: l10n.shadowRecordingStop,
              child: Semantics(
                label: l10n.shadowRecordingStop,
                button: true,
                child: EnjoyPressable(
                  onTap: onStop,
                  borderRadius: BorderRadius.circular(stopSize / 2),
                  pressedScale: 0.94,
                  child: SizedBox(
                    width: stopSize,
                    height: stopSize,
                    child: Center(
                      child: DockRecordRing(
                        diskSize: stopSize - (phone ? 4 : 12),
                        dotShape: DockRecordDotShape.stopSquare,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(width: 40),
      ],
    );
    if (phone) {
      return Center(child: group);
    }
    return SizedBox(
      height: 76,
      child: Row(
        children: [
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: DockReadout(
                    mediaId: mediaId,
                    recording: true,
                    showHint: showLineMeta,
                  ),
                ),
              ],
            ),
          ),
          group,
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                DockSpeedButton(rate: playbackRate, onOpen: onSpeed),
                const SizedBox(width: 6),
                const TransportVolumeButton(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
