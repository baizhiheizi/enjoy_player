/// The player top bar's compact phone layout.
library;

import 'dart:async' show unawaited;

import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/features/player/application/player_collapse.dart';
import 'package:enjoy_player/features/player/application/player_lens_provider.dart';
import 'package:enjoy_player/features/player/domain/playback_session.dart';
import 'package:enjoy_player/features/player/presentation/widgets/player_top_bar_actions.dart';
import 'package:enjoy_player/features/player/presentation/widgets/player_top_bar_mode_segmented.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

const double _phoneRowHeight = 56;
const double _phoneOuterSlotWidth = 88;

/// Phone top bar: single 56px row for video sessions; adds a padded title
/// row beneath for audio-only sessions.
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
    final title = chrome?.mediaTitle ?? '';
    final showAudioTitleRow = chrome?.mediaType != 'video' && title.isNotEmpty;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: _phoneRowHeight,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    EnjoyIconButton(
                      icon: EnjoyIcons.chevronDown,
                      tooltip: l10n.hotkeysDescToggleExpand,
                      variant: EnjoyButtonVariant.ghost,
                      size: t.iconButtonSizePhone,
                      onPressed: () =>
                          unawaited(collapseExpandedPlayer(ref, context)),
                    ),
                    PlayerTopBarShareAction(
                      mediaId: mediaId,
                      echoActive: echoActive,
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: _phoneOuterSlotWidth,
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: PlayerTopBarModeSegmented(
                    lens: lens,
                    lensesEnabled: echoEnabled,
                    compact: true,
                  ),
                ),
              ),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    PlayerTopBarSubtitlesAction(
                      mediaId: mediaId,
                      showLabel: false,
                      iconSize: t.iconButtonSizePhone,
                    ),
                    PlayerTopBarMoreAction(
                      mediaId: mediaId,
                      size: t.iconButtonSizePhone,
                    ),
                  ],
                ),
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
  }
}
