/// The player top bar's right cluster: Highlights toggle, Subtitles chip,
/// ⋯ More and the Share wrapper.
library;

import 'dart:async' show unawaited;

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/presentation/share_poster_slot.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/domain/transcript_line.dart';
import 'package:enjoy_player/features/player/application/player_interactions.dart';
import 'package:enjoy_player/features/player/application/player_lens_provider.dart';
import 'package:enjoy_player/features/player/domain/player_lens.dart';
import 'package:enjoy_player/features/player/presentation/widgets/player_more_menu.dart';
import 'package:enjoy_player/features/player/presentation/widgets/player_top_bar_chip.dart';
import 'package:enjoy_player/features/transcript/application/media_highlights_controller.dart';
import 'package:enjoy_player/features/transcript/application/transcript_lines_provider.dart';
import 'package:enjoy_player/features/transcript/presentation/subtitle_track_picker_sheet.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class PlayerTopBarHighlightsAction extends ConsumerWidget {
  const PlayerTopBarHighlightsAction({
    required this.mediaId,
    required this.enabled,
    this.width,
    this.height = 44,
    super.key,
  });

  final String mediaId;
  final bool enabled;
  final double? width;
  final double height;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context)!;
    final isOpen = ref.watch(
      mediaHighlightsCtrlProvider(mediaId).select((s) => s.isOpen),
    );
    final tooltip = isOpen
        ? l10n.highlightsBackToTranscript
        : l10n.highlightsToggleLabel;
    final fg = isOpen
        ? t.originalInk
        : (enabled ? t.ink2 : t.ink3.withValues(alpha: 0.45));

    Future<void> toggle() async {
      final lens = ref.read(playerLensProvider);
      if (lens != PlayerLens.listen) {
        await ref
            .read(playerInteractionsProvider)
            .selectLens(PlayerLens.listen);
      }
      if (!context.mounted) return;
      final ctrl = ref.read(mediaHighlightsCtrlProvider(mediaId).notifier);
      final currentlyOpen = ref
          .read(mediaHighlightsCtrlProvider(mediaId))
          .isOpen;
      if (lens != PlayerLens.listen && currentlyOpen) return;
      final primaryLines =
          ref.read(transcriptLinesForMediaProvider(mediaId)).value ??
          const <TranscriptLine>[];
      final secondaryLines =
          ref.read(secondaryTranscriptLinesForMediaProvider(mediaId)).value ??
          const <TranscriptLine>[];
      ctrl.toggleOpen(
        primaryLines: primaryLines,
        secondaryLines: secondaryLines,
      );
    }

    return Tooltip(
      message: tooltip,
      child: EnjoyPressable(
        key: const ValueKey('player-top-bar-highlights'),
        onTap: enabled ? () => unawaited(toggle()) : null,
        shape: const CircleBorder(),
        pressedScale: 0.94,
        washColor: t.sunk,
        selected: isOpen,
        semanticsLabel: tooltip,
        child: SizedBox(
          width: width ?? height,
          height: height,
          child: Center(
            child: AnimatedContainer(
              duration: t.motionFast,
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: isOpen ? t.originalSoft : Colors.transparent,
                shape: BoxShape.circle,
              ),
              child: Icon(
                isOpen ? EnjoyIcons.starFill : EnjoyIcons.star,
                size: 18,
                color: fg,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class PlayerTopBarSubtitlesAction extends ConsumerStatefulWidget {
  const PlayerTopBarSubtitlesAction({
    required this.mediaId,
    required this.showLabel,
    this.iconSize,
    this.iconHeight,
    super.key,
  });

  final String mediaId;
  final bool showLabel;
  final double? iconSize;
  final double? iconHeight;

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
      final w = widget.iconSize ?? 40;
      final h = widget.iconHeight ?? w;
      final t = EnjoyThemeTokens.of(context);
      return Tooltip(
        message: l10n.subtitlesPanelTitle,
        child: EnjoyPressable(
          key: const ValueKey('player-top-bar-subtitles'),
          onTap: _open ? null : () => unawaited(_toggle()),
          shape: const CircleBorder(),
          pressedScale: 0.94,
          washColor: t.sunk,
          semanticsLabel: l10n.subtitlesPanelTitle,
          child: SizedBox(
            width: w,
            height: h,
            child: Center(
              child: Icon(EnjoyIcons.subtitles, size: 19, color: t.ink2),
            ),
          ),
        ),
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

class PlayerTopBarMoreAction extends ConsumerWidget {
  const PlayerTopBarMoreAction({
    required this.mediaId,
    this.size,
    this.height,
    super.key,
  });

  final String mediaId;
  final double? size;
  final double? height;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final w = size ?? 40;
    final h = height ?? w;
    if (height != null) {
      return Tooltip(
        message: l10n.playerMore,
        child: EnjoyPressable(
          key: const ValueKey('player-top-bar-more'),
          onTap: () => openPlayerMoreMenu(context, ref, mediaId),
          shape: const CircleBorder(),
          pressedScale: 0.94,
          washColor: t.sunk,
          semanticsLabel: l10n.playerMore,
          child: SizedBox(
            width: w,
            height: h,
            child: Center(
              child: Icon(EnjoyIcons.more, size: 19, color: t.ink2),
            ),
          ),
        ),
      );
    }
    return EnjoyIconButton(
      key: const ValueKey('player-top-bar-more'),
      icon: EnjoyIcons.more,
      tooltip: l10n.playerMore,
      variant: EnjoyButtonVariant.ghost,
      size: size,
      onPressed: () => openPlayerMoreMenu(context, ref, mediaId),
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
