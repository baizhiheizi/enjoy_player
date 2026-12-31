/// Compact audio replay toggle wired to [speechDnaAudioPreviewProvider].
library;

import 'dart:async';

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/interaction/haptics.dart';
import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/features/speech_dna/application/speech_dna_audio_preview.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class SpeechDnaAudioButton extends ConsumerWidget {
  const SpeechDnaAudioButton({
    required this.url,
    this.label,
    this.compact = false,
    super.key,
  });

  final String url;
  final String? label;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final preview = ref.watch(speechDnaAudioPreviewProvider);
    final isPlaying = preview.isPlayingUrl(url);
    final isLoading = preview.isLoadingUrl(url);
    final hasError = preview.hasErrorFor(url);

    final tooltip = hasError
        ? l10n.speechDnaAudioError
        : isPlaying
        ? l10n.speechDnaPauseAudioTooltip
        : l10n.speechDnaPlayAudioTooltip;

    void onTap() {
      unawaited(ref.read(speechDnaAudioPreviewProvider.notifier).toggle(url));
    }

    if (compact) {
      final isPhone = MediaQuery.sizeOf(context).width < t.breakpointCompact;
      final buttonSize = isPhone ? t.iconButtonSizePhone : t.iconButtonSize;
      if (isLoading) {
        return Tooltip(
          message: tooltip,
          child: SizedBox(
            width: buttonSize,
            height: buttonSize,
            child: const Center(child: LoadingIcon(size: 16, strokeWidth: 2)),
          ),
        );
      }
      if (hasError) {
        final radius = BorderRadius.circular(buttonSize * 0.32);
        return Tooltip(
          message: tooltip,
          child: EnjoyPressable(
            onTap: () {
              Haptics.selection(context);
              onTap();
            },
            borderRadius: radius,
            semanticsLabel: tooltip,
            child: SizedBox(
              width: buttonSize,
              height: buttonSize,
              child: Center(
                child: Icon(
                  EnjoyIcons.play,
                  size: buttonSize * 0.48,
                  color: t.danger,
                ),
              ),
            ),
          ),
        );
      }
      return EnjoyIconButton(
        icon: isPlaying ? EnjoyIcons.pause : EnjoyIcons.play,
        tooltip: tooltip,
        variant: isPlaying
            ? EnjoyButtonVariant.primary
            : EnjoyButtonVariant.ghost,
        onPressed: onTap,
      );
    }

    if (hasError) {
      final isPhone = MediaQuery.sizeOf(context).width < t.breakpointCompact;
      final radius = BorderRadius.circular(t.radiusControl);
      return EnjoyPressable(
        onTap: () {
          Haptics.selection(context);
          onTap();
        },
        borderRadius: radius,
        semanticsLabel: l10n.speechDnaAudioError,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: isPhone ? t.iconButtonSizePhone : t.controlHeightSm,
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: t.space12, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(EnjoyIcons.warning, size: 15, color: t.danger),
                SizedBox(width: t.space8 - 1),
                Text(
                  l10n.speechDnaAudioError,
                  style: tt.labelLarge?.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: t.danger,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return EnjoyButton.ghost(
      size: EnjoyButtonSize.small,
      icon: isLoading ? null : (isPlaying ? EnjoyIcons.pause : EnjoyIcons.play),
      onPressed: isLoading ? null : onTap,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isLoading) ...[
            const LoadingIcon(size: 14, strokeWidth: 2),
            const SizedBox(width: 6),
          ],
          Text(label ?? l10n.speechDnaPlayAudioTooltip),
        ],
      ),
    );
  }
}
