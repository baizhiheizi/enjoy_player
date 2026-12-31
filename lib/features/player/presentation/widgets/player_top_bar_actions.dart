/// The player top bar's right cluster: the Subtitles chip, ⋯ More and the
/// Share wrapper.
library;

import 'dart:async' show unawaited;

import 'package:enjoy_player/core/presentation/share_poster_slot.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/features/player/presentation/widgets/player_more_menu.dart';
import 'package:enjoy_player/features/player/presentation/widgets/player_top_bar_chip.dart';
import 'package:enjoy_player/features/transcript/presentation/subtitle_track_picker_sheet.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class PlayerTopBarSubtitlesAction extends ConsumerStatefulWidget {
  const PlayerTopBarSubtitlesAction({
    required this.mediaId,
    required this.showLabel,
    this.iconSize,
    super.key,
  });

  final String mediaId;
  final bool showLabel;
  final double? iconSize;

  @override
  ConsumerState<PlayerTopBarSubtitlesAction> createState() =>
      _PlayerTopBarSubtitlesActionState();
}

class _PlayerTopBarSubtitlesActionState
    extends ConsumerState<PlayerTopBarSubtitlesAction> {
  bool _open = false;

  Future<void> _toggle() async {
    setState(() => _open = true);
    try {
      await showSubtitleTrackPicker(context, ref, widget.mediaId);
    } finally {
      if (mounted) setState(() => _open = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    if (!widget.showLabel) {
      return EnjoyIconButton(
        key: const ValueKey('player-top-bar-subtitles'),
        icon: EnjoyIcons.subtitles,
        tooltip: l10n.subtitlesPanelTitle,
        variant: EnjoyButtonVariant.ghost,
        size: widget.iconSize,
        onPressed: _open ? null : () => unawaited(_toggle()),
      );
    }
    return PlayerTopBarChip(
      key: const ValueKey('player-top-bar-subtitles'),
      icon: EnjoyIcons.subtitles,
      label: l10n.subtitles,
      tooltip: l10n.subtitlesPanelTitle,
      showLabel: true,
      open: _open,
      onTap: _open ? null : () => unawaited(_toggle()),
    );
  }
}

class PlayerTopBarMoreAction extends StatelessWidget {
  const PlayerTopBarMoreAction({required this.mediaId, this.size, super.key});

  final String mediaId;
  final double? size;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return EnjoyIconButton(
      key: const ValueKey('player-top-bar-more'),
      icon: EnjoyIcons.more,
      tooltip: l10n.playerMore,
      variant: EnjoyButtonVariant.ghost,
      size: size,
      onPressed: () => openPlayerMoreMenu(context, mediaId),
    );
  }
}

class PlayerTopBarShareAction extends StatelessWidget {
  const PlayerTopBarShareAction({
    required this.mediaId,
    required this.echoActive,
    this.labeled = false,
    super.key,
  });

  final String mediaId;
  final bool echoActive;
  final bool labeled;

  @override
  Widget build(BuildContext context) {
    if (!echoActive) return const SizedBox.shrink();
    final t = EnjoyThemeTokens.of(context);
    return IconTheme(
      data: IconThemeData(size: 18, color: t.ink2),
      child: SharePracticePosterSlot(mediaId: mediaId, labeled: labeled),
    );
  }
}
