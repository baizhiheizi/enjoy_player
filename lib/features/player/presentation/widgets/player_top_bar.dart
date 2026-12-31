/// Duet player top bar (ADR-0093, canvas v30) — collapse + title/meta, the
/// centered mode switch, then Share, the Subtitles chip and ⋯ More.
library;

import 'dart:async' show unawaited;
import 'dart:math' as math;

import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/core/presentation/language_labels.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/utils/time_format.dart';
import 'package:enjoy_player/features/hotkeys/presentation/hotkey_tooltip_label.dart';
import 'package:enjoy_player/features/player/application/echo_mode_provider.dart';
import 'package:enjoy_player/features/player/application/player_collapse.dart';
import 'package:enjoy_player/features/player/application/player_controller.dart';
import 'package:enjoy_player/features/player/application/player_lens_provider.dart';
import 'package:enjoy_player/features/player/domain/playback_session.dart';
import 'package:enjoy_player/features/player/presentation/widgets/player_top_bar_actions.dart';
import 'package:enjoy_player/features/player/presentation/widgets/player_top_bar_mode_segmented.dart';
import 'package:enjoy_player/features/player/presentation/widgets/player_top_bar_phone.dart';
import 'package:enjoy_player/features/transcript/application/transcript_lines_provider.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

export 'player_top_bar_mode_segmented.dart' show echoModeShortcutVisible;

class PlayerTopBar extends ConsumerWidget {
  const PlayerTopBar({required this.mediaId, super.key});

  final String mediaId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context)!;
    final tt = Theme.of(context).textTheme;
    final chrome = ref.watch(playerControllerProvider.select(playbackChromeOf));
    final echoActive = ref.watch(echoModeProvider.select((e) => e.active));
    final lens = ref.watch(playerLensProvider);
    final hasLines =
        ref.watch(transcriptHasLinesForMediaProvider(mediaId)).value ?? false;
    final collapseTooltip = hotkeyTooltipLabel(
      ref,
      'player.toggleExpand',
      l10n.hotkeysDescToggleExpand,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final phone = constraints.maxWidth < t.breakpointCompact;
        return Container(
          height: phone ? null : t.playerTopBarHeight,
          decoration: BoxDecoration(
            color: t.paper,
            border: phone ? null : Border(bottom: BorderSide(color: t.line)),
          ),
          padding: EdgeInsets.fromLTRB(phone ? 4 : 10, 0, phone ? 4 : 14, 0),
          child: phone
              ? PlayerTopBarPhone(
                  mediaId: mediaId,
                  chrome: chrome,
                  echoEnabled: hasLines,
                )
              : Row(
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          EnjoyIconButton(
                            icon: EnjoyIcons.chevronDown,
                            tooltip: collapseTooltip,
                            variant: EnjoyButtonVariant.ghost,
                            size: t.iconButtonSize,
                            onPressed: () =>
                                unawaited(collapseExpandedPlayer(ref, context)),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  chrome?.mediaTitle ?? '',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: tt.labelLarge?.copyWith(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: t.ink,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  _metaLine(context, ref, chrome),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: tt.labelSmall?.copyWith(
                                    fontSize: 12.5,
                                    color: t.ink3,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: math.max(
                          120,
                          constraints.maxWidth -
                              24 -
                              2 * (3 * t.iconButtonSize + 8),
                        ),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: PlayerTopBarModeSegmented(
                          lens: lens,
                          lensesEnabled: hasLines,
                          showIcons: constraints.maxWidth >= 760,
                          showKeycaps: constraints.maxWidth >= 900,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          if (constraints.maxWidth >= 1100) ...[
                            PlayerTopBarShareAction(
                              mediaId: mediaId,
                              echoActive: echoActive,
                              labeled: true,
                            ),
                            const SizedBox(width: 4),
                          ],
                          PlayerTopBarHighlightsAction(
                            mediaId: mediaId,
                            enabled: hasLines,
                            width: t.iconButtonSize,
                            height: t.iconButtonSize,
                          ),
                          const SizedBox(width: 4),
                          PlayerTopBarSubtitlesAction(
                            mediaId: mediaId,
                            showLabel: constraints.maxWidth >= 980,
                            iconSize: t.iconButtonSize,
                          ),
                          const SizedBox(width: 4),
                          PlayerTopBarMoreAction(
                            mediaId: mediaId,
                            size: t.iconButtonSize,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
        );
      },
    );
  }

  String _metaLine(
    BuildContext context,
    WidgetRef ref,
    PlaybackChrome? chrome,
  ) {
    if (chrome == null) return '';
    final l10n = AppLocalizations.of(context)!;
    final kind = chrome.mediaType == 'video'
        ? l10n.miniPlayerMediaVideo
        : l10n.miniPlayerMediaAudio;
    final duration = formatDurationHmsSeconds(chrome.durationSeconds);
    final language = languageEndonymLabel(chrome.language);
    final native = languageEndonymLabel(
      ref.read(appPreferencesCtrlProvider).value?.effectiveNativeLanguage,
    );
    return [
      kind,
      duration,
      ?language,
      if (native != null && native != language) native,
    ].join(' · ');
  }
}
