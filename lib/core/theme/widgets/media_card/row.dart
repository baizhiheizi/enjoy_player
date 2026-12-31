/// Horizontal [MediaCardRow] for list views (audio) — Aurora list row.
library;

import 'dart:io';

import 'package:enjoy_player/core/platform/mobile_platform.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/media_card/artwork_stack.dart';
import 'package:enjoy_player/core/theme/widgets/media_card/helpers.dart';
import 'package:enjoy_player/core/theme/widgets/media_card/media_card_sync_badge.dart';
import 'package:enjoy_player/core/theme/widgets/media_card/mono_chips.dart';
import 'package:enjoy_player/core/theme/widgets/media_card/pressable.dart';
import 'package:enjoy_player/core/theme/widgets/media_card/tile_overlays.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

class MediaCardRow extends StatelessWidget {
  const MediaCardRow({
    super.key,
    required this.title,
    required this.onTap,
    this.thumbnailFile,
    this.thumbnailNetworkUrl,
    this.coverSeed,
    this.subtitle,
    this.language,
    this.durationLabel,
    this.providerBadge,
    this.cloudSyncBadge,
    this.isVideo = false,
    this.accentColor,
    this.trailing,
    this.onMoreActions,
    this.moreActionsTooltip,
    this.onDelete,
    this.deleteTooltip,
    this.onLanguageTap,
    this.languageTooltip,
    this.heroArtworkMediaId,
    this.maxTitleLines = 1,
  });

  final String title;

  /// Titles longer than this wrap; rows with a subtitle line keep 1.
  final int maxTitleLines;
  final VoidCallback onTap;
  final File? thumbnailFile;
  final String? thumbnailNetworkUrl;
  final String? coverSeed;
  final String? subtitle;

  /// Short language code chip (`EN`) before the duration.
  final String? language;
  final VoidCallback? onLanguageTap;
  final String? languageTooltip;

  /// Mono duration at the trailing edge (`0:56`).
  final String? durationLabel;

  /// Source label on thumbnail (e.g. YouTube).
  final String? providerBadge;

  /// Cloud-sync state pill rendered on the thumbnail top-right. When set,
  /// a small icon-only pill indicates whether the audio is synced, queued
  /// for sync, or local-only.
  final MediaCardSyncBadge? cloudSyncBadge;
  final bool isVideo;
  final Color? accentColor;
  final Widget? trailing;

  /// Overflow actions (`⋯`) shown visibly on touch/compact widths and on hover
  /// on desktop, and invoked on mobile long-press when [trailing] is null.
  final VoidCallback? onMoreActions;
  final String? moreActionsTooltip;

  /// When non-null (and [trailing] / [onMoreActions] are null): delete beside
  /// the chevron on pointer platforms; mobile long-press opens delete sheet.
  final VoidCallback? onDelete;

  /// Label for hover tooltip and mobile delete sheet when [onDelete] is non-null.
  final String? deleteTooltip;

  /// When set, artwork participates in a [Hero] into the player transport tile.
  final String? heroArtworkMediaId;

  Widget _buildTrailing(
    BuildContext context,
    EnjoyThemeTokens t,
    ValueListenable<bool> hoverListenable,
  ) {
    final languageLabel = language;
    final duration = durationLabel;
    final meta = <Widget>[
      if (languageLabel != null)
        MediaCardMonoChip(
          label: languageLabel,
          fillColor: t.sunk,
          textColor: t.ink2,
          onTap: onLanguageTap,
          tooltip: languageTooltip,
        ),
      if (duration != null)
        isMobilePlatform
            ? Text(
                duration,
                style: enjoyMonoStyle(context, size: 13, color: t.ink2),
              )
            : SizedBox(
                width: 64,
                child: Text(
                  duration,
                  textAlign: TextAlign.end,
                  style: enjoyMonoStyle(context, size: 13, color: t.ink2),
                ),
              ),
    ];
    final compactViewport =
        isMobilePlatform ||
        MediaQuery.sizeOf(context).width < t.breakpointCompact;
    final Widget? action;
    if (trailing != null) {
      action = trailing;
    } else if (onMoreActions != null) {
      action = MediaCardMoreTrigger(
        alwaysVisible: compactViewport,
        hoverListenable: hoverListenable,
        tooltip: moreActionsTooltip,
        onPressed: onMoreActions!,
        size: compactViewport ? t.iconButtonSizePhone : 34,
      );
    } else if (onDelete != null && showMediaCardPointerDeleteButton()) {
      action = ValueListenableBuilder<bool>(
        valueListenable: hoverListenable,
        builder: (context, hover, child) =>
            MediaCardHoverReveal(hover: hover, child: child!),
        child: EnjoyIconButton(
          icon: EnjoyIcons.delete,
          variant: EnjoyButtonVariant.ghost,
          size: 34,
          tooltip: mediaCardDeleteTooltip(context, deleteTooltip),
          onPressed: onDelete,
        ),
      );
    } else {
      action = null;
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, w) in meta.indexed) ...[
          if (i > 0) const SizedBox(width: 10),
          w,
        ],
        if (action != null) ...[const SizedBox(width: 8), action],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final artRadius = BorderRadius.circular(10);

    return MediaCardPressable(
      onTap: onTap,
      onMoreActions: trailing == null ? onMoreActions : null,
      onDelete: trailing == null ? onDelete : null,
      deleteTooltip: deleteTooltip,
      borderRadius: BorderRadius.circular(t.radiusTile),
      pressedScale: 0.99,
      builder: (context, hoverListenable) {
        return Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(12, 12, 16, 12),
          child: Row(
            children: [
              SizedBox(
                width: 56,
                height: 56,
                child: MediaCardArtworkStack(
                  borderRadius: artRadius,
                  thumbnailFile: thumbnailFile,
                  thumbnailNetworkUrl: thumbnailNetworkUrl,
                  coverSeed: coverSeed,
                  isVideo: isVideo,
                  thumbnailWidth: 56,
                  heroArtworkMediaId: heroArtworkMediaId,
                  providerBadge: providerBadge,
                  cloudSyncBadge: cloudSyncBadge,
                  compact: true,
                ),
              ),
              SizedBox(width: t.space12 + 2),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: maxTitleLines,
                      overflow: TextOverflow.ellipsis,
                      style: tt.titleSmall?.copyWith(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        letterSpacing: enjoyLetterSpacing(context, -0.1),
                        height: 1.3,
                        color: t.ink,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 3),
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tt.bodySmall?.copyWith(
                          fontSize: 12.5,
                          color: t.ink3,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 12),
              _buildTrailing(context, t, hoverListenable),
            ],
          ),
        );
      },
    );
  }
}
