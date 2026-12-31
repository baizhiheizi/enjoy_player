/// Scaffold bodies for [ExpandedPlayerScreen] (loading, error, main chrome).
library;

import 'dart:async' show unawaited;

import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/platform/linux_platform_availability.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/error_state.dart';
import 'package:enjoy_player/core/theme/widgets/skeleton.dart';
import 'package:enjoy_player/core/utils/local_thumbnail.dart'
    show thumbnailCacheWidthFor;
import 'package:enjoy_player/data/db/video_row_for_media_provider.dart';
import 'package:enjoy_player/features/player/application/local_thumbnail_provider.dart';
import 'package:enjoy_player/features/player/application/player_collapse.dart';
import 'package:enjoy_player/features/player/application/player_engine_provider.dart';
import 'package:enjoy_player/features/player/application/player_preferences_provider.dart';
import 'package:enjoy_player/features/player/application/player_surface_registry.dart';
import 'package:enjoy_player/features/player/application/youtube_open_preview_provider.dart';
import 'package:enjoy_player/features/player/domain/playback_session.dart';
import 'package:enjoy_player/features/player/presentation/layouts/audio_player_layout.dart';
import 'package:enjoy_player/features/player/presentation/layouts/video_player_layout.dart';
import 'package:enjoy_player/features/player/presentation/widgets/player_loading_stage.dart';
import 'package:enjoy_player/features/player/presentation/widgets/player_margin.dart';
import 'package:enjoy_player/features/player/presentation/widgets/player_top_bar.dart';
import 'package:enjoy_player/features/player/presentation/widgets/youtube_loading_video_stage.dart';
import 'package:enjoy_player/features/player/presentation/widgets/youtube_unavailable_message.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_panel.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// Centered loading indicator while [openMediaActionProvider] resolves.
class ExpandedPlayerLoadingBody extends ConsumerWidget {
  const ExpandedPlayerLoadingBody({
    super.key,
    required this.colorScheme,
    required this.mediaId,
  });

  final ColorScheme colorScheme;
  final String mediaId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final preview = ref.watch(youtubeOpenPreviewProvider(mediaId));
    final isYoutube = preview.maybeWhen(
      data: (p) => p != null,
      orElse: () => false,
    );
    final videoRow = ref.watch(videoRowForMediaProvider(mediaId));
    final isLocalVideo = videoRow.maybeWhen(
      data: (row) => row != null,
      orElse: () => false,
    );

    return Scaffold(
      backgroundColor: colorScheme.surface,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _LoadingTopBar(),
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (isYoutube)
                  Align(
                    alignment: Alignment.topCenter,
                    child: YoutubeLoadingVideoStage(
                      mediaId: mediaId,
                      overlayBuilder: (_) => const SizedBox.shrink(),
                    ),
                  )
                else if (isLocalVideo)
                  Align(
                    alignment: Alignment.topCenter,
                    child: _LocalLoadingVideoStage(
                      thumbnailUrl: videoRow.value!.thumbnailUrl,
                    ),
                  )
                else
                  const Center(child: SkeletonAppBootstrap()),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The 60px top-bar slot with only the collapse chevron while the session
/// is still opening.
class _LoadingTopBar extends ConsumerWidget {
  const _LoadingTopBar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = EnjoyThemeTokens.of(context);
    final tooltip =
        AppLocalizations.of(context)?.hotkeysDescToggleExpand ??
        MaterialLocalizations.of(context).backButtonTooltip;
    final phone = MediaQuery.sizeOf(context).width < t.breakpointCompact;
    return Container(
      height: phone ? 44 : t.playerTopBarHeight,
      padding: EdgeInsets.symmetric(horizontal: phone ? 4 : 10),
      decoration: BoxDecoration(
        color: t.paper,
        border: phone ? null : Border(bottom: BorderSide(color: t.line)),
      ),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: EnjoyIconButton(
          icon: EnjoyIcons.chevronDown,
          tooltip: tooltip,
          variant: EnjoyButtonVariant.ghost,
          size: phone ? t.iconButtonSizePhone : t.iconButtonSize,
          onPressed: () => unawaited(collapseExpandedPlayer(ref, context)),
        ),
      ),
    );
  }
}

/// 16:9 portal target while local / URL [openMedia] is in flight.
class _LocalLoadingVideoStage extends ConsumerWidget {
  const _LocalLoadingVideoStage({this.thumbnailUrl});

  /// Local artwork for the media being opened, shown under the skeleton so
  /// the open window reads as "this video is loading" instead of a black
  /// flash.
  final String? thumbnailUrl;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final thumbAsync = ref.watch(localThumbnailFileProvider(thumbnailUrl));
    final thumb = thumbAsync.value;
    return PlayerLoadingStage(
      surfaceId: PlayerSurfaceIds.expandedPlayer,
      overlayBuilder: (_) => const SizedBox.shrink(),
      child: LayoutBuilder(
        builder: (context, constraints) {
          return ColoredBox(
            color: Colors.black,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (thumb != null)
                  Image.file(
                    thumb,
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                    cacheWidth: thumbnailCacheWidthFor(constraints.maxWidth),
                  ),
                const Center(child: SkeletonAppBootstrap()),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Non-relocate open failure (generic message; no raw exception text).
class ExpandedPlayerGenericErrorBody extends StatelessWidget {
  const ExpandedPlayerGenericErrorBody({
    super.key,
    required this.colorScheme,
    this.onRetry,
  });

  final ColorScheme colorScheme;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      backgroundColor: colorScheme.surface,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _LoadingTopBar(),
          Expanded(
            child: ErrorState(
              message: l10n.playerOpenGenericError,
              onRetry: onRetry,
            ),
          ),
        ],
      ),
    );
  }
}

/// YouTube open on a device without a usable playback runtime (ADR-0091):
/// localized notice + "open in browser" fallback when the video URL is known.
class ExpandedPlayerYoutubeUnavailableBody extends StatelessWidget {
  const ExpandedPlayerYoutubeUnavailableBody({
    super.key,
    required this.colorScheme,
    this.youtubeUrl,
    this.reason,
  });

  final ColorScheme colorScheme;

  final String? youtubeUrl;

  final YouTubeUnavailableReason? reason;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final youtubeUrl = this.youtubeUrl;
    return Scaffold(
      backgroundColor: colorScheme.surface,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _LoadingTopBar(),
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      youtubeUnavailableMessage(l10n, reason),
                      textAlign: TextAlign.center,
                    ),
                    if (youtubeUrl != null) ...[
                      const SizedBox(height: 16),
                      EnjoyButton.secondary(
                        onPressed: () => _openInBrowser(context, youtubeUrl),
                        icon: EnjoyIcons.link,
                        child: Text(l10n.youtubeOpenInBrowser),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openInBrowser(BuildContext context, String url) async {
    try {
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } on Object {
      if (context.mounted) {
        AppNotice.error(
          context,
          AppLocalizations.of(context)!.playerOpenGenericError,
        );
      }
    }
  }
}

/// Main expanded player: Duet top bar over the video/audio layout.
class ExpandedPlayerChromeBody extends ConsumerWidget {
  const ExpandedPlayerChromeBody({
    super.key,
    required this.mediaId,
    required this.chrome,
  });

  final String mediaId;
  final PlaybackChrome chrome;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isVideo = chrome.mediaType == 'video';
    final engine = ref.watch(playerEngineProvider);
    final splitPx = ref.watch(
      playerPreferencesCtrlProvider.select(
        (p) => p.videoTranscriptSplitWidthPx,
      ),
    );
    final transcript = TranscriptPanel(mediaId: mediaId);

    final mediaBody = isVideo
        ? VideoPlayerLayout(
            engine: engine,
            transcript: transcript,
            initialTranscriptSplitWidthPx: splitPx,
            onTranscriptSplitWidthCommitted: (w) => ref
                .read(playerPreferencesCtrlProvider.notifier)
                .setVideoTranscriptSplitWidthPx(w),
          )
        : AudioPlayerLayout(transcript: transcript);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PlayerTopBar(mediaId: mediaId),
          Expanded(child: PlayerMarginLayout(child: mediaBody)),
        ],
      ),
    );
  }
}
