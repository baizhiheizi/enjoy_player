/// Streaming status row shown while a Craft entry is still streaming.
library;

import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/features/craft/application/craft_stream_session.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

class CraftStreamingPlaceholder extends StatelessWidget {
  const CraftStreamingPlaceholder({this.status, super.key});

  final String? status;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final label = switch (status) {
      kCraftStreamStatusTranscribing => l10n.craftStreamingTranscribing,
      kCraftStreamStatusSynthesizing => l10n.craftStreamingSynthesizing,
      _ => l10n.craftStreamingRewriting,
    };
    return Row(
      children: [
        LoadingIcon(size: 16, color: t.brandInk),
        SizedBox(width: t.space8),
        Text(
          label,
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(color: t.ink2),
        ),
      ],
    );
  }
}
