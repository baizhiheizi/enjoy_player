/// Presentational widgets for [HighlightCraftRemixSheet].
library;

import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/domain/craft/craft_entry.dart';
import 'package:enjoy_player/features/transcript/application/media_highlights_controller.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class RemixSourceQuoteBox extends StatelessWidget {
  const RemixSourceQuoteBox({required this.item, super.key});

  final MediaHighlightItem item;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    return Container(
      padding: EdgeInsets.all(t.space12),
      decoration: ShapeDecoration(
        color: t.ground,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(t.radiusControl),
          side: BorderSide(color: t.line),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            item.text,
            style: tt.bodyMedium?.copyWith(color: t.ink2, height: 1.4),
          ),
          if (item.reusableChunk != null) ...[
            SizedBox(height: t.space4),
            Text(
              item.reusableChunk!,
              style: tt.labelMedium?.copyWith(
                color: t.originalInk,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class RemixResultSection extends StatelessWidget {
  const RemixResultSection({
    required this.selectedVariant,
    required this.activeText,
    required this.tip,
    required this.hasAudio,
    required this.isLoadingAudio,
    required this.isPlayingAudio,
    required this.onSelectVariant,
    required this.onToggleAudio,
    super.key,
  });

  final CraftVariant selectedVariant;
  final String activeText;
  final String? tip;
  final bool hasAudio;
  final bool isLoadingAudio;
  final bool isPlayingAudio;
  final ValueChanged<CraftVariant> onSelectVariant;
  final VoidCallback onToggleAudio;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context)!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: t.space8,
          children: [
            for (final variant in CraftVariant.values)
              ChoiceChip(
                label: Text(_variantLabel(l10n, variant)),
                selected: selectedVariant == variant,
                onSelected: (_) => onSelectVariant(variant),
              ),
          ],
        ),
        SizedBox(height: t.space12),
        Container(
          padding: EdgeInsets.all(t.space12),
          decoration: ShapeDecoration(
            color: t.paper,
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(t.radiusCard),
              side: BorderSide(color: t.line),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                activeText,
                style: tt.bodyLarge?.copyWith(color: t.ink, height: 1.45),
              ),
              if (tip != null && tip!.trim().isNotEmpty) ...[
                SizedBox(height: t.space8),
                Text(tip!, style: tt.bodySmall?.copyWith(color: t.ink2)),
              ],
              SizedBox(height: t.space8),
              EnjoyButton.secondary(
                size: EnjoyButtonSize.small,
                icon: isPlayingAudio ? EnjoyIcons.stop : EnjoyIcons.play,
                onPressed: (!hasAudio || isLoadingAudio) ? null : onToggleAudio,
                child: Text(
                  isPlayingAudio ? l10n.remixStopAudio : l10n.remixPlayAudio,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _variantLabel(AppLocalizations l10n, CraftVariant variant) =>
      switch (variant) {
        CraftVariant.natural => l10n.remixVariantNatural,
        CraftVariant.concise => l10n.remixVariantConcise,
        CraftVariant.formal => l10n.remixVariantFormal,
      };
}
