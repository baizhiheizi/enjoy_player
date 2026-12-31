/// Semantic action pills (Pronounce, Save/Saved, Copy) for the lookup header.
library;

import 'dart:async';

import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/interaction/haptics.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/platform/mobile_platform.dart';
import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/features/lookup/domain/lookup_request.dart';
import 'package:enjoy_player/features/pronounce/application/pronounce_playback_controller.dart';
import 'package:enjoy_player/features/pronounce/domain/pronounce_locale.dart';
import 'package:enjoy_player/features/pronounce/domain/pronounce_target.dart';
import 'package:enjoy_player/features/subscription/presentation/credits_failure_actions.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_normalize.dart';
import 'package:enjoy_player/features/vocabulary/presentation/add_to_vocabulary_control.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Single row of labeled semantic action pills matching Duet `DWord` / `PWord`.
class LookupActionPillsRow extends StatelessWidget {
  const LookupActionPillsRow({
    required this.request,
    required this.onCopy,
    required this.expandPills,
    super.key,
  });

  final LookupRequest request;
  final VoidCallback onCopy;
  final bool expandPills;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context)!;
    final hasSave =
        request.mediaVocabularyContext != null &&
        normalizeWord(request.selectedText).isNotEmpty;

    Widget slot(Widget child) =>
        expandPills ? Expanded(child: child) : Flexible(child: child);

    return Row(
      children: [
        slot(
          LookupPronouncePill(
            text: request.selectedText,
            localeTag: request.sourceLanguage,
            expand: expandPills,
          ),
        ),
        if (hasSave) ...[
          SizedBox(width: t.space8),
          slot(
            AddToVocabularyControl(
              key: const ValueKey('lookup-save-pill'),
              request: request,
              asPill: true,
              expand: expandPills,
            ),
          ),
        ],
        SizedBox(width: t.space8),
        slot(
          _LookupActionPill(
            key: const ValueKey('lookup-copy-pill'),
            background: t.sunk,
            foreground: t.ink,
            tooltip: l10n.lookupCopy,
            semanticsLabel: l10n.lookupCopy,
            icon: Icon(EnjoyIcons.copy, size: 16, color: t.ink),
            label: l10n.lookupCopy,
            expand: expandPills,
            onTap: onCopy,
          ),
        ),
      ],
    );
  }
}

/// Original-voice tinted pill that pronounces the looked-up text.
class LookupPronouncePill extends ConsumerWidget {
  const LookupPronouncePill({
    required this.text,
    required this.localeTag,
    this.expand = false,
    super.key,
  });

  final String text;
  final String localeTag;
  final bool expand;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context)!;
    final playback = ref.watch(pronouncePlaybackControllerProvider);
    final target = PronounceTarget.tryCreate(
      text: text,
      localeTag: localeTag,
      surfaceId: PronounceSurfaceId.lookup,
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

    final fg = enabled ? t.originalInk : t.ink3;
    final bg = enabled ? t.originalSoft : t.sunk;

    Future<void> onTap() async {
      if (isLoading) {
        Haptics.selection(context);
        await ref.read(pronouncePlaybackControllerProvider.notifier).stop();
        return;
      }
      if (!canTap) return;
      final notifier = ref.read(pronouncePlaybackControllerProvider.notifier);
      try {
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
        ? LoadingIcon(size: 16, strokeWidth: 2, color: fg)
        : Icon(
            isPlaying ? EnjoyIcons.stop : EnjoyIcons.volume,
            size: 16,
            color: fg,
          );

    return _LookupActionPill(
      key: const ValueKey('lookup-pronounce-pill'),
      background: bg,
      foreground: fg,
      tooltip: tooltip,
      semanticsLabel: tooltip,
      icon: icon,
      label: l10n.vocabularyPronounce,
      expand: expand,
      onTap: enabled ? () => unawaited(onTap()) : null,
    );
  }
}

class _LookupActionPill extends StatelessWidget {
  const _LookupActionPill({
    required this.background,
    required this.foreground,
    required this.tooltip,
    required this.semanticsLabel,
    required this.icon,
    required this.label,
    required this.expand,
    required this.onTap,
    super.key,
  });

  final Color background;
  final Color foreground;
  final String tooltip;
  final String semanticsLabel;
  final Widget icon;
  final String label;
  final bool expand;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final minHeight = expand || isMobilePlatform ? t.iconButtonSizePhone : 36.0;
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
            semanticsLabel: semanticsLabel,
            excludeSemantics: true,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: minHeight),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: t.space12,
                  vertical: t.space8 - 2,
                ),
                child: Row(
                  mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    icon,
                    SizedBox(width: t.space8 - 2),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tt.labelMedium?.copyWith(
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
}
