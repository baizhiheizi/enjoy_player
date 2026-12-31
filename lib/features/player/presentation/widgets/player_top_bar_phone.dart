/// The player top bar's compact phone layout (44px row, borderless tabs,
/// symmetric back + right cluster without a reserved Share slot).
library;

import 'dart:async' show unawaited;

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/features/player/application/player_collapse.dart';
import 'package:enjoy_player/features/player/application/player_lens_provider.dart';
import 'package:enjoy_player/features/player/domain/playback_session.dart';
import 'package:enjoy_player/features/player/presentation/widgets/player_top_bar_actions.dart';
import 'package:enjoy_player/features/player/presentation/widgets/player_top_bar_mode_segmented.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

const double kPlayerTopBarPhoneHeight = 44;

/// Phone top bar: single 44px row for video sessions; adds a padded title
/// row beneath for audio-only sessions.
class PlayerTopBarPhone extends ConsumerWidget {
  const PlayerTopBarPhone({
    required this.mediaId,
    required this.chrome,
    required this.echoEnabled,
    super.key,
  });

  final String mediaId;
  final PlaybackChrome? chrome;
  final bool echoEnabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context)!;
    final lens = ref.watch(playerLensProvider);
    final title = chrome?.mediaTitle ?? '';
    final showAudioTitleRow = chrome?.mediaType != 'video' && title.isNotEmpty;

    return LayoutBuilder(
      builder: (context, constraints) {
        final tight = constraints.maxWidth < 352;
        final backWidth = tight ? 36.0 : 40.0;
        final actionWidth = tight ? 34.0 : 36.0;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: kPlayerTopBarPhoneHeight,
              child: Row(
                children: [
                  Tooltip(
                    message: l10n.hotkeysDescToggleExpand,
                    child: EnjoyPressable(
                      onTap: () =>
                          unawaited(collapseExpandedPlayer(ref, context)),
                      shape: const CircleBorder(),
                      pressedScale: 0.94,
                      washColor: t.sunk,
                      semanticsLabel: l10n.hotkeysDescToggleExpand,
                      child: SizedBox(
                        width: backWidth,
                        height: kPlayerTopBarPhoneHeight,
                        child: Center(
                          child: Icon(
                            EnjoyIcons.chevronDown,
                            size: 20,
                            color: t.ink2,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: PlayerTopBarModeSegmented(
                          lens: lens,
                          lensesEnabled: echoEnabled,
                          compact: true,
                        ),
                      ),
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      PlayerTopBarHighlightsAction(
                        mediaId: mediaId,
                        enabled: echoEnabled,
                        width: actionWidth,
                        height: kPlayerTopBarPhoneHeight,
                      ),
                      PlayerTopBarSubtitlesAction(
                        mediaId: mediaId,
                        showLabel: false,
                        iconSize: actionWidth,
                        iconHeight: kPlayerTopBarPhoneHeight,
                      ),
                      PlayerTopBarMoreAction(
                        mediaId: mediaId,
                        size: actionWidth,
                        height: kPlayerTopBarPhoneHeight,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (showAudioTitleRow)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tt.labelLarge?.copyWith(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: t.ink,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
