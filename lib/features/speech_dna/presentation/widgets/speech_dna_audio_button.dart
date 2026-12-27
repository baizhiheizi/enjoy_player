/// Compact audio replay toggle wired to [speechDnaAudioPreviewProvider].
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/features/speech_dna/application/speech_dna_audio_preview.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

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
      return Tooltip(
        message: tooltip,
        child: isLoading
            ? const SizedBox(
                width: 32,
                height: 32,
                child: Center(child: LoadingIcon(size: 16, strokeWidth: 2)),
              )
            : EnjoyIconButton(
                icon: isPlaying ? EnjoyIcons.pause : EnjoyIcons.play,
                tooltip: tooltip,
                size: 32,
                variant: hasError
                    ? EnjoyButtonVariant.destructive
                    : (isPlaying
                          ? EnjoyButtonVariant.primary
                          : EnjoyButtonVariant.ghost),
                onPressed: onTap,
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
          Text(
            hasError
                ? l10n.speechDnaAudioError
                : (label ?? l10n.speechDnaPlayAudioTooltip),
          ),
        ],
      ),
    );
  }
}
