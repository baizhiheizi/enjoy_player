/// Shared tap-to-play pronounce control.
library;

import 'dart:async';

import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/interaction/enjoy_tappable.dart';
import 'package:enjoy_player/core/interaction/haptics.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/features/pronounce/application/pronounce_playback_controller.dart';
import 'package:enjoy_player/features/pronounce/domain/pronounce_locale.dart';
import 'package:enjoy_player/features/pronounce/domain/pronounce_target.dart';
import 'package:enjoy_player/features/subscription/presentation/credits_failure_actions.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class PronounceIconButton extends ConsumerWidget {
  const PronounceIconButton({
    super.key,
    required this.text,
    required this.localeTag,
    required this.surfaceId,
    this.compact = false,
    this.enabled = true,
    this.beforePlay,
    this.label,
  });

  final String text;
  final String localeTag;
  final PronounceSurfaceId surfaceId;
  final bool compact;
  final bool enabled;

  /// Optional hook before model playback starts (e.g. stop take preview).
  final Future<void> Function()? beforePlay;

  /// When set, render icon + [label] as an accent text control.
  final String? label;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final playback = ref.watch(pronouncePlaybackControllerProvider);
    final target = PronounceTarget.tryCreate(
      text: text,
      localeTag: localeTag,
      surfaceId: surfaceId,
    );

    final trimmed = text.trim();
    final String? disabledReason;
    if (!enabled || trimmed.isEmpty) {
      disabledReason = l10n.pronounceUnavailableLanguage;
    } else if (trimmed.length > kPronounceMaxChars) {
      disabledReason = l10n.pronounceTextTooLong;
    } else if (target == null) {
      disabledReason = l10n.pronounceUnavailableLanguage;
    } else {
      disabledReason = null;
    }

    final isLoading = target != null && playback.isLoadingFor(target);
    final isPlaying = target != null && playback.isPlayingFor(target);
    final canTap = enabled && target != null;

    final tooltip = isLoading
        ? l10n.pronounceLoading
        : isPlaying
        ? l10n.pronounceStop
        : (disabledReason ?? l10n.pronouncePlay);

    final iconSize = compact ? 20.0 : 18.0;
    final buttonSize = compact ? 40.0 : 44.0;
    final t = EnjoyThemeTokens.of(context);
    final enabledOrLoading = canTap || isLoading;
    final foreground = label != null
        ? (enabledOrLoading ? t.originalInk : t.ink3)
        : scheme.onSurfaceVariant;
    final style = IconButton.styleFrom(
      minimumSize: Size(buttonSize, buttonSize),
      fixedSize: label == null ? Size(buttonSize, buttonSize) : null,
      foregroundColor: foreground,
    );

    Future<void> onPressed() async {
      if (isLoading) {
        Haptics.selection(context);
        await ref.read(pronouncePlaybackControllerProvider.notifier).stop();
        return;
      }
      if (!canTap) return;
      final notifier = ref.read(pronouncePlaybackControllerProvider.notifier);
      try {
        if (!isPlaying) {
          await beforePlay?.call();
        }
        await notifier.play(target);
      } on AuthFailure {
        if (!context.mounted) return;
        AppNotice.info(context, l10n.pronounceSignInRequired);
      } on CreditsFailure catch (failure) {
        if (!context.mounted) return;
        final router = GoRouter.of(context);
        AppNotice.warning(
          context,
          creditsFailureMessage(failure, l10n),
          action: creditsCtaAction(router, l10n),
        );
      } on AppFailure {
        if (!context.mounted) return;
        AppNotice.error(context, l10n.pronounceFailed);
      }
    }

    final icon = isLoading
        ? LoadingIcon(size: iconSize, strokeWidth: 2, color: foreground)
        : Icon(
            isPlaying ? EnjoyIcons.stop : EnjoyIcons.volume,
            size: isPlaying ? iconSize + 2 : iconSize,
          );

    if (label != null) {
      final isPhone = MediaQuery.sizeOf(context).width < t.breakpointCompact;
      final minHeight = isPhone ? t.iconButtonSizePhone : 36.0;
      final bg = enabledOrLoading ? t.originalSoft : t.sunk;
      final radius = BorderRadius.circular(t.radiusControl);
      final pillIcon = isLoading
          ? LoadingIcon(size: 16, strokeWidth: 2, color: foreground)
          : Icon(
              isPlaying ? EnjoyIcons.stop : EnjoyIcons.volume,
              size: 16,
              color: foreground,
            );
      return Tooltip(
        message: tooltip,
        child: DecoratedBox(
          decoration: ShapeDecoration(
            color: bg,
            shape: RoundedSuperellipseBorder(borderRadius: radius),
          ),
          child: ClipRSuperellipse(
            borderRadius: radius,
            child: EnjoyPressable(
              borderRadius: radius,
              semanticsLabel: tooltip,
              excludeSemantics: true,
              onTap: enabledOrLoading ? () => unawaited(onPressed()) : null,
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: minHeight),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: t.space12,
                    vertical: t.space8 - 2,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      pillIcon,
                      SizedBox(width: t.space8 - 2),
                      Flexible(
                        child: Text(
                          label!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.labelMedium
                              ?.copyWith(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: foreground,
                              ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    if (isLoading) {
      return IconButton(
        tooltip: tooltip,
        style: style,
        onPressed: onPressed,
        icon: icon,
      );
    }

    return EnjoyTappableIcon(
      tooltip: tooltip,
      semanticLabel: tooltip,
      iconSize: isPlaying ? iconSize + 2 : iconSize,
      icon: isPlaying ? EnjoyIcons.stop : EnjoyIcons.volume,
      color: foreground,
      style: style,
      onPressed: canTap ? onPressed : null,
    );
  }
}
