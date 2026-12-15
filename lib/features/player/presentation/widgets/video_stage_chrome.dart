/// Video stage column, paused title scrim, and identity-stable overlay chrome.
library;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:enjoy_player/core/interaction/haptics.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/features/player/application/player_controller.dart';
import 'package:enjoy_player/features/player/application/player_engine.dart';
import 'package:enjoy_player/features/player/application/player_engine_capabilities_provider.dart';
import 'package:enjoy_player/features/player/application/player_state_providers.dart';
import 'package:enjoy_player/features/player/application/player_surface_registry.dart';
import 'package:enjoy_player/features/player/domain/playback_session.dart';
import 'package:enjoy_player/features/player/presentation/widgets/player_surface_target.dart';
import 'package:enjoy_player/features/player/presentation/widgets/video_line_info_chip.dart';
import 'package:enjoy_player/features/player/presentation/widgets/video_paused_gate.dart';
import 'package:enjoy_player/features/player/presentation/widgets/youtube_login_video_frame_button.dart';
import 'package:enjoy_player/features/player/presentation/widgets/youtube_open_in_browser_button.dart';
import 'package:enjoy_player/features/player/presentation/widgets/youtube_video_poster.dart';

class VideoColumn extends StatelessWidget {
  const VideoColumn({required this.engine, this.bottomInset = 0, super.key});

  final PlayerEngine engine;
  final double bottomInset;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: EnjoyThemeTokens.of(context).video,
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: VideoStageWithChrome(engine: engine),
      ),
    );
  }
}

class VideoPausedTitleOverlay extends ConsumerWidget {
  const VideoPausedTitleOverlay({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isPlaying = ref.watch(playerIsPlayingProvider).value ?? false;
    final isBuffering = ref.watch(playerIsBufferingProvider).value ?? false;
    final chrome = ref.watch(playerControllerProvider.select(playbackChromeOf));
    final isVisible = !isPlaying || isBuffering;
    final title = chrome?.mediaTitle ?? '';

    return Align(
      alignment: Alignment.topCenter,
      child: IgnorePointer(
        ignoring: !isVisible,
        child: AnimatedOpacity(
          opacity: isVisible ? 1.0 : 0.0,
          duration: const Duration(milliseconds: 200),
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: 0.55),
                  Colors.black.withValues(alpha: 0.0),
                ],
              ),
            ),
            child: SizedBox(
              height: kToolbarHeight,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(54, 0, 12, 0),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class VideoStageWithChrome extends ConsumerStatefulWidget {
  const VideoStageWithChrome({required this.engine, super.key});

  final PlayerEngine engine;

  @override
  ConsumerState<VideoStageWithChrome> createState() =>
      _VideoStageWithChromeState();
}

class _VideoStageWithChromeState extends ConsumerState<VideoStageWithChrome> {
  PlayerSurfaceOverlayBuilder? _overlayBuilder;

  void _rebuildOverlayBuilder() {
    final isYoutube = ref.read(playerEnginePlaysYoutubeProvider);
    _overlayBuilder = (ctx) => MouseRegion(
      opaque: false,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (!isYoutube)
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: Haptics.wrapTap(
                  ctx,
                  () =>
                      ref.read(playerControllerProvider.notifier).togglePlay(),
                ),
                child: const ColoredBox(color: Colors.transparent),
              ),
            ),
          const VideoPausedTitleOverlay(),
          if (isYoutube) ...[
            const PositionedDirectional(
              start: 12,
              bottom: 12,
              child: VideoLineInfoChip(),
            ),
            const PositionedDirectional(
              bottom: 12,
              end: 8,
              child: VideoPausedGate(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    YoutubeOpenInBrowserButton(),
                    SizedBox(width: 6),
                    YoutubeLoginVideoFrameButton(),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _rebuildOverlayBuilder();
  }

  @override
  void didUpdateWidget(covariant VideoStageWithChrome oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.engine, widget.engine)) {
      _rebuildOverlayBuilder();
    }
  }

  @override
  Widget build(BuildContext context) {
    final engine = widget.engine;
    final isYoutube = ref.watch(playerEnginePlaysYoutubeProvider);

    return PlayerSurfaceTarget(
      id: PlayerSurfaceIds.expandedPlayer,
      overlayBuilder: _overlayBuilder,
      child: ColoredBox(
        color: Colors.black,
        child: !isYoutube
            ? const SizedBox.expand()
            : YoutubeVideoPoster(
                primaryUrl: engine.metadata?.posterUrl,
                visible: true,
              ),
      ),
    );
  }
}
