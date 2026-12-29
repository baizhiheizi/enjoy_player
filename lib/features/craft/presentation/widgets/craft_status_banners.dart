/// Status banners shown above the Craft feed for async preparation and routing.
library;

import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/features/craft/domain/craft_draft.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

class CraftStatusBanners extends StatelessWidget {
  const CraftStatusBanners({
    required this.longAudioPhase,
    required this.isPreparingDraft,
    required this.longTextPhase,
    super.key,
  });

  final CraftLongAudioPhase? longAudioPhase;
  final bool isPreparingDraft;
  final CraftLongTextPhase? longTextPhase;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final items = <(Key, String)>[
      if (longAudioPhase == CraftLongAudioPhase.uploading)
        (
          const ValueKey('craft-long-audio-status'),
          l10n.craftUploadingLongAudio,
        ),
      if (longAudioPhase == CraftLongAudioPhase.transcribing)
        (
          const ValueKey('craft-long-audio-status'),
          l10n.craftTranscribingLongAudio,
        ),
      if (isPreparingDraft)
        (
          const ValueKey('craft-preparing-draft-status'),
          l10n.craftPreparingDraftStatus,
        ),
      if (longTextPhase == CraftLongTextPhase.translating)
        (
          const ValueKey('craft-long-text-status'),
          l10n.craftTranslatingLongText,
        ),
      if (longTextPhase == CraftLongTextPhase.synthesizing)
        (
          const ValueKey('craft-long-text-status'),
          l10n.craftSynthesizingLongAudio,
        ),
    ];
    if (items.isEmpty) return const SizedBox.shrink();

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) SizedBox(height: t.space8),
          Container(
            key: items[i].$1,
            padding: EdgeInsets.symmetric(
              horizontal: t.space12,
              vertical: t.space8,
            ),
            decoration: ShapeDecoration(
              color: t.brandSoft,
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(t.radiusControl),
                side: BorderSide(color: t.line),
              ),
            ),
            child: Row(
              children: [
                LoadingIcon(size: 16, color: t.brandInk),
                SizedBox(width: t.space8),
                Expanded(
                  child: Text(
                    items[i].$2,
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: t.brandInk),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
