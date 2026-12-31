/// Video stage column and identity-stable overlay chrome.
library;

import 'package:enjoy_player/core/interaction/haptics.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/features/player/application/player_controller.dart';
import 'package:enjoy_player/features/player/application/player_engine.dart';
import 'package:enjoy_player/features/player/application/player_engine_capabilities_provider.dart';
import 'package:enjoy_player/features/player/application/player_surface_registry.dart';
import 'package:enjoy_player/features/player/presentation/widgets/player_surface_target.dart';
import 'package:enjoy_player/features/player/presentation/widgets/video_line_info_chip.dart';
import 'package:enjoy_player/features/player/presentation/widgets/video_paused_gate.dart';
import 'package:enjoy_player/features/player/presentation/widgets/youtube_login_video_frame_button.dart';
import 'package:enjoy_player/features/player/presentation/widgets/youtube_open_in_browser_button.dart';
import 'package:enjoy_player/features/player/presentation/widgets/youtube_video_poster.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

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
    _overlayBuilder = (ctx) {
      final isCompact =
          MediaQuery.sizeOf(ctx).width <
          EnjoyThemeTokens.of(ctx).breakpointCompact;
      return MouseRegion(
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
                    () => ref
                        .read(playerControllerProvider.notifier)
                        .togglePlay(),
                  ),
                  child: const ColoredBox(color: Colors.transparent),
                ),
              ),
            if (isYoutube && !isCompact) ...[
              const PositionedDirectional(
                top: 10,
                start: 10,
                child: VideoLineInfoChip(),
              ),
              const PositionedDirectional(
                top: 10,
                end: 10,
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
    };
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
