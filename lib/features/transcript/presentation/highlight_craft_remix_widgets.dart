/// Presentational widgets for [HighlightCraftRemixSheet].
library;

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_segmented_control.dart';
import 'package:enjoy_player/core/theme/widgets/sheet_header.dart';
import 'package:enjoy_player/domain/craft/craft_entry.dart';
import 'package:enjoy_player/features/transcript/application/media_highlights_controller.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class RemixSheetTitleHeader extends StatelessWidget {
  const RemixSheetTitleHeader({
    required this.compact,
    required this.title,
    required this.onClose,
    super.key,
  });

  final bool compact;
  final String title;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    if (compact) return SheetHeader(title: title);
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(t.space20, t.space20, t.space12, t.space12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: tt.titleMedium?.copyWith(
                color: t.ink,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          EnjoyIconButton(
            icon: EnjoyIcons.close,
            variant: EnjoyButtonVariant.ghost,
            tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
            onPressed: onClose,
          ),
        ],
      ),
    );
  }
}

class RemixSourceQuoteBox extends StatelessWidget {
  const RemixSourceQuoteBox({
    required this.item,
    this.onInsertPhrase,
    super.key,
  });

  final MediaHighlightItem item;
  final VoidCallback? onInsertPhrase;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final phrase = item.reusableChunk?.trim();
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
            style: tt.bodyMedium?.copyWith(color: t.ink2, height: 1.45),
          ),
          if (phrase != null && phrase.isNotEmpty) ...[
            SizedBox(height: t.space8),
            EnjoyPressable(
              key: const ValueKey('remix-quick-insert-phrase'),
              onTap: onInsertPhrase,
              borderRadius: BorderRadius.circular(t.radiusFull),
              pressedScale: 0.96,
              washColor: t.originalSoft,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: ShapeDecoration(
                  color: t.originalSoft,
                  shape: StadiumBorder(side: BorderSide(color: t.originalLine)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(EnjoyIcons.add, size: 13, color: t.originalInk),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        phrase,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tt.labelMedium?.copyWith(
                          fontSize: 12.5,
                          color: t.originalInk,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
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
    required this.isGeneratingAudio,
    required this.isLoadingAudio,
    required this.isPlayingAudio,
    required this.onSelectVariant,
    required this.onToggleAudio,
    required this.onCopy,
    super.key,
  });

  final CraftVariant selectedVariant;
  final String activeText;
  final String? tip;
  final bool hasAudio;
  final bool isGeneratingAudio;
  final bool isLoadingAudio;
  final bool isPlayingAudio;
  final ValueChanged<CraftVariant> onSelectVariant;
  final VoidCallback onToggleAudio;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context)!;
    final audioBusy = isLoadingAudio || isGeneratingAudio;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EnjoySegmentedControl<CraftVariant>(
          expand: true,
          value: selectedVariant,
          segments: [
            for (final variant in CraftVariant.values)
              EnjoySegment<CraftVariant>(
                value: variant,
                label: _variantLabel(l10n, variant),
              ),
          ],
          onChanged: onSelectVariant,
        ),
        SizedBox(height: t.space12),
        Container(
          padding: EdgeInsets.all(t.space16),
          decoration: ShapeDecoration(
            color: t.paper,
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(t.radiusLg),
              side: BorderSide(color: t.line),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                activeText,
                style: tt.bodyLarge?.copyWith(color: t.ink, height: 1.5),
              ),
              if (tip != null && tip!.trim().isNotEmpty) ...[
                SizedBox(height: t.space8),
                Text(
                  tip!,
                  style: tt.bodySmall?.copyWith(color: t.ink2, height: 1.4),
                ),
              ],
              SizedBox(height: t.space12),
              Row(
                children: [
                  EnjoyButton.secondary(
                    size: EnjoyButtonSize.small,
                    icon: audioBusy
                        ? null
                        : (isPlayingAudio ? EnjoyIcons.stop : EnjoyIcons.play),
                    onPressed: (!hasAudio || audioBusy) ? null : onToggleAudio,
                    child: audioBusy
                        ? Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              LoadingIcon(
                                size: 14,
                                strokeWidth: 2,
                                color: t.ink2,
                              ),
                              SizedBox(width: t.space8),
                              Text(l10n.remixAudioGenerating),
                            ],
                          )
                        : Text(
                            isPlayingAudio
                                ? l10n.remixStopAudio
                                : l10n.remixPlayAudio,
                          ),
                  ),
                  SizedBox(width: t.space8),
                  EnjoyButton.ghost(
                    size: EnjoyButtonSize.small,
                    icon: EnjoyIcons.copy,
                    onPressed: activeText.trim().isEmpty ? null : onCopy,
                    child: Text(l10n.lookupCopy),
                  ),
                ],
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
