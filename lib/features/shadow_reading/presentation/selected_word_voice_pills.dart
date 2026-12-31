part of 'selected_word_panel.dart';

class _OriginalWordPill extends ConsumerWidget {
  const _OriginalWordPill({
    required this.text,
    required this.localeTag,
    required this.beforePlay,
  });

  final String text;
  final String localeTag;
  final Future<void> Function() beforePlay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context)!;
    final playback = ref.watch(pronouncePlaybackControllerProvider);
    final target = PronounceTarget.tryCreate(
      text: text,
      localeTag: localeTag,
      surfaceId: PronounceSurfaceId.assessment,
    );

    final trimmed = text.trim();
    final String? disabledReason;
    if (trimmed.isEmpty) {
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
    final canTap = target != null;
    final enabled = canTap || isLoading;
    final tooltip = isLoading
        ? l10n.pronounceLoading
        : isPlaying
        ? l10n.pronounceStop
        : (disabledReason ?? l10n.pronouncePlay);

    Future<void> onTap() async {
      if (isLoading) {
        Haptics.selection(context);
        await ref.read(pronouncePlaybackControllerProvider.notifier).stop();
        return;
      }
      if (!canTap) return;
      final notifier = ref.read(pronouncePlaybackControllerProvider.notifier);
      try {
        if (!isPlaying) {
          await beforePlay();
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

    final fg = enabled ? t.originalInk : t.ink3.withValues(alpha: 0.55);
    final bg = enabled ? t.originalSoft : t.paper;

    return _VoiceActionPill(
      key: const ValueKey('selected-word-original-pill'),
      tooltip: tooltip,
      background: bg,
      foreground: fg,
      icon: isLoading
          ? LoadingIcon(size: 16, strokeWidth: 2, color: fg)
          : Icon(
              isPlaying ? EnjoyIcons.stop : EnjoyIcons.volume,
              size: 16,
              color: fg,
            ),
      label: l10n.assessmentVoiceOriginal,
      onTap: enabled ? () => unawaited(onTap()) : null,
    );
  }
}

class _MyTakeWordPill extends StatelessWidget {
  const _MyTakeWordPill({
    required this.tooltip,
    required this.label,
    required this.playing,
    required this.enabled,
    required this.onTap,
  });

  final String tooltip;
  final String label;
  final bool playing;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final fg = enabled ? t.youInk : t.ink3.withValues(alpha: 0.55);
    final bg = enabled ? t.youSoft : t.paper;

    return _VoiceActionPill(
      key: const ValueKey('selected-word-take-pill'),
      tooltip: tooltip,
      background: bg,
      foreground: fg,
      icon: Icon(
        playing ? EnjoyIcons.stop : EnjoyIcons.speak,
        size: 16,
        color: fg,
      ),
      label: label,
      onTap: enabled ? onTap : null,
    );
  }
}

class _VoiceActionPill extends StatelessWidget {
  const _VoiceActionPill({
    required this.tooltip,
    required this.background,
    required this.foreground,
    required this.icon,
    required this.label,
    required this.onTap,
    super.key,
  });

  final String tooltip;
  final Color background;
  final Color foreground;
  final Widget icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final minHeight = isMobilePlatform ? t.iconButtonSizePhone : 38.0;
    final radius = BorderRadius.circular(t.radiusControl);

    return Tooltip(
      message: tooltip,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: background,
          shape: RoundedSuperellipseBorder(borderRadius: radius),
        ),
        child: ClipRSuperellipse(
          borderRadius: radius,
          child: EnjoyPressable(
            borderRadius: radius,
            onTap: onTap,
            semanticsLabel: tooltip,
            excludeSemantics: true,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: minHeight),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: t.space12,
                  vertical: t.space8 - 2,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    icon,
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(
                              fontSize: 13,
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
}
