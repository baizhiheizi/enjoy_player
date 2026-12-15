/// Title + position line for the transport bar (wide layout).
library;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_fade_slide_transition.dart';
import 'package:enjoy_player/core/utils/time_format.dart';
import 'package:enjoy_player/features/player/application/display_position_provider.dart';
import 'package:enjoy_player/features/player/domain/playback_session.dart';

class TransportMetaRow extends ConsumerWidget {
  const TransportMetaRow({super.key, required this.chrome});

  final PlaybackChrome chrome;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = EnjoyThemeTokens.of(context);
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    return AnimatedSwitcher(
      duration: t.motionStandard,
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, anim) => enjoyFadeSlideTransition(
        anim,
        child,
        begin: const Offset(0, 0.08),
        fadeCurve: Curves.linear,
      ),
      child: Column(
        key: ValueKey<String>(chrome.mediaId),
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            chrome.mediaTitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: tt.titleSmall?.copyWith(
              fontWeight: FontWeight.w600,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(height: 2),
          Consumer(
            builder: (context, ref, _) {
              final label = ref.watch(
                displayPositionProvider.select((posAsync) {
                  final pos = switch (posAsync) {
                    AsyncData(:final value) => value,
                    _ => Duration.zero,
                  };
                  return formatDurationHms(pos);
                }),
              );
              return Text(
                '$label / ${formatDurationHmsSeconds(chrome.durationSeconds)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: enjoyMonoStyle(
                  context,
                  size: 11,
                  color: cs.onSurfaceVariant,
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
