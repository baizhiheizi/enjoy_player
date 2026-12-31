/// Echo-mode controls row for the Duet player dock (ADR-0093).
library;

import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/features/player/presentation/widgets/dock_pill.dart';
import 'package:enjoy_player/features/player/presentation/widgets/player_dock_readout.dart';
import 'package:enjoy_player/features/player/presentation/widgets/player_dock_record_controls.dart';
import 'package:enjoy_player/features/player/presentation/widgets/player_dock_transport_buttons.dart';
import 'package:enjoy_player/features/player/presentation/widgets/transport/transport_volume_button.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Phone row and a desktop layout with the sunk stadium pill grouping
/// play/pause + record.
class DockEchoControls extends StatelessWidget {
  const DockEchoControls({
    super.key,
    required this.mediaId,
    required this.phone,
    required this.recording,
    required this.showLineMeta,
    required this.playbackRate,
    required this.playing,
    required this.onPrev,
    required this.onNext,
    required this.onReplay,
    required this.onTogglePlay,
    required this.onRecord,
    required this.onSpeed,
    this.prevEnabled = true,
    this.nextEnabled = true,
  });

  final String mediaId;
  final bool phone;
  final bool recording;
  final bool showLineMeta;
  final double playbackRate;
  final bool playing;
  final bool prevEnabled;
  final bool nextEnabled;
  final Future<void> Function() onPrev;
  final Future<void> Function() onNext;
  final Future<void> Function() onReplay;
  final VoidCallback onTogglePlay;
  final VoidCallback onRecord;
  final VoidCallback onSpeed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final left = Row(
      children: [
        Flexible(
          child: DockReadout(
            mediaId: mediaId,
            recording: recording,
            showHint: showLineMeta,
          ),
        ),
      ],
    );
    final playPause = DockPlayPausePill(
      phone: phone,
      playing: playing,
      onToggle: onTogglePlay,
    );
    final record = DockRecordButton(phone: phone, onToggle: onRecord);
    final replay = DockIconButton(
      icon: EnjoyIcons.replay,
      tooltip: l10n.replayLine,
      width: phone ? 44 : 44,
      onTap: onReplay,
    );
    final skipBack = DockIconButton(
      icon: EnjoyIcons.skipBack,
      tooltip: l10n.previousLine,
      enabled: prevEnabled,
      width: phone ? 38 : 44,
      onTap: onPrev,
    );
    final skipForward = DockIconButton(
      icon: EnjoyIcons.skipForward,
      tooltip: l10n.nextLine,
      enabled: nextEnabled,
      width: phone ? 38 : 44,
      onTap: onNext,
    );
    if (phone) {
      return SizedBox(
        height: 44,
        child: Row(
          children: [
            replay,
            const Spacer(),
            skipBack,
            const SizedBox(width: 2),
            playPause,
            const SizedBox(width: 6),
            record,
            const SizedBox(width: 2),
            skipForward,
            const Spacer(),
            DockSpeedButton(rate: playbackRate, onOpen: onSpeed),
          ],
        ),
      );
    }
    final center = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        replay,
        skipBack,
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: DockPillGroup(phone: phone, children: [playPause, record]),
        ),
        skipForward,
      ],
    );
    final right = Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        DockSpeedButton(rate: playbackRate, onOpen: onSpeed),
        const SizedBox(width: 6),
        const TransportVolumeButton(),
      ],
    );

    return SizedBox(
      height: 68,
      child: Row(
        children: [
          Expanded(child: left),
          center,
          Expanded(child: right),
        ],
      ),
    );
  }
}
