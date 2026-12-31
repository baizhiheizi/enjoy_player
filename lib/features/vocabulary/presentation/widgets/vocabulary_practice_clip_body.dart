/// Clip mini-player body for the vocabulary practice sheet.
library;

import 'package:enjoy_player/core/platform/mobile_platform.dart';
import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/features/player/application/player_controller.dart';
import 'package:enjoy_player/features/player/application/player_state_providers.dart';
import 'package:enjoy_player/features/player/application/player_surface_registry.dart';
import 'package:enjoy_player/features/player/presentation/widgets/player_surface_target.dart';
import 'package:enjoy_player/features/player/presentation/widgets/youtube_video_poster.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_review_session.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_review_practice.dart';
import 'package:enjoy_player/features/vocabulary/presentation/vocabulary_text_style.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class VocabularyPracticeClipBody extends ConsumerWidget {
  const VocabularyPracticeClipBody({
    super.key,
    required this.startSec,
    required this.endSec,
  });

  final double startSec;
  final double endSec;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final phase = ref.watch(
      vocabularyReviewSessionProvider.select((s) => s.practicePhase),
    );
    final player = ref.watch(playerControllerProvider.notifier);
    final hasSession = ref.watch(
      playerControllerProvider.select((s) => s != null),
    );
    final thumbnailUrl = ref.watch(
      playerControllerProvider.select((s) => s?.thumbnailUrl),
    );
    final playing =
        hasSession && (ref.watch(playerIsPlayingProvider).value ?? false);
    final mediaError = ref.watch(
      vocabularyReviewSessionProvider.select((s) => s.mediaError),
    );
    final engine = player.engineIdentity().resolveOrNull();
    final claimSurface = phase == ReviewPracticePhase.clipReady;
    final opening = phase == ReviewPracticePhase.clipOpening;

    final poster = YoutubeVideoPoster(
      primaryUrl: engine?.metadata?.posterUrl ?? thumbnailUrl,
      visible: true,
    );

    Widget underlay;
    if (mediaError != null) {
      underlay = ColoredBox(
        color: t.video,
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(t.space16),
            child: Text(
              l10n.vocabularyMediaOpenFailed,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: Colors.white),
            ),
          ),
        ),
      );
    } else if (opening || engine == null) {
      underlay = ColoredBox(
        color: t.video,
        child: Stack(
          fit: StackFit.expand,
          children: [
            poster,
            const Center(
              child: LoadingIcon(
                size: 28,
                strokeWidth: 2.5,
                color: Colors.white,
              ),
            ),
          ],
        ),
      );
    } else {
      underlay = ColoredBox(color: t.video, child: poster);
    }

    final startMs = (startSec * 1000).round();
    final durationMs = ((endSec - startSec) * 1000).round();

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRSuperellipse(
          borderRadius: BorderRadius.circular(t.radiusTile),
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: PlayerSurfaceTarget(
              id: PlayerSurfaceIds.vocabularyClip,
              enabled: claimSurface && mediaError == null,
              child: underlay,
            ),
          ),
        ),
        SizedBox(height: t.space12),
        Row(
          children: [
            EnjoyIconButton(
              icon: playing ? EnjoyIcons.pause : EnjoyIcons.play,
              variant: EnjoyButtonVariant.secondary,
              size: isMobilePlatform ? t.iconButtonSizePhone : 38,
              tooltip: playing
                  ? l10n.vocabularyPracticePause
                  : l10n.vocabularyPlaySegment,
              onPressed: (!claimSurface || mediaError != null)
                  ? null
                  : () => ref
                        .read(playerControllerProvider.notifier)
                        .togglePlay(),
            ),
            SizedBox(width: t.space12),
            Expanded(
              child: Text(
                l10n.vocabularyLocatorLabel(
                  formatVocabularyMmSs(startMs),
                  formatVocabularyDurationSec(durationMs),
                ),
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: t.ink2,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
