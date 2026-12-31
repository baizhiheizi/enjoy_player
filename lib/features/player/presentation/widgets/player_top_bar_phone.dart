/// The player top bar's compact two-row phone layout.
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

/// Phone top bar (the `Phone` board): row 1 = chevron · Listen / Echo ·
/// Share · CC; row 2 = title with the `Line n of m` caption.
class PlayerTopBarPhone extends ConsumerWidget {
  const PlayerTopBarPhone({
    required this.mediaId,
    required this.chrome,
    required this.echoActive,
    required this.echoEnabled,
    super.key,
  });

  final String mediaId;
  final PlaybackChrome? chrome;
  final bool echoActive;
  final bool echoEnabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context)!;
    final lens = ref.watch(playerLensProvider);

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Row(
          children: [
            Tooltip(
              message: l10n.hotkeysDescToggleExpand,
              child: EnjoyPressable(
                onTap: () => unawaited(collapseExpandedPlayer(ref, context)),
                borderRadius: BorderRadius.circular(t.radiusControl),
                pressedScale: 0.94,
                semanticsLabel: l10n.hotkeysDescToggleExpand,
                child: SizedBox(
                  width: 38,
                  height: 38,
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
            PlayerTopBarShareAction(mediaId: mediaId, echoActive: echoActive),
            PlayerTopBarSubtitlesAction(mediaId: mediaId, showLabel: false),
          ],
        ),
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 10, end: 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  chrome?.mediaTitle ?? '',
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
          ),
        ),
      ],
    );
  }
}
