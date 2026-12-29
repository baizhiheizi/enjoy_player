/// Shared sub-widgets for the Craft draft review and edit-source dialogs.
library;

import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/features/craft/domain/craft_draft.dart';
import 'package:enjoy_player/features/craft/domain/craft_request.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

class CraftRawTranscriptBox extends StatelessWidget {
  const CraftRawTranscriptBox({
    required this.rawText,
    required this.expanded,
    required this.enabled,
    required this.onToggle,
    this.onUseRaw,
    this.rawTextKey = const ValueKey('craft-draft-raw-text'),
    super.key,
  });

  final String rawText;
  final bool expanded;
  final bool enabled;
  final VoidCallback onToggle;
  final VoidCallback? onUseRaw;
  final Key rawTextKey;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context)!;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: t.space12, vertical: t.space8),
      decoration: ShapeDecoration(
        color: t.ground,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(t.radiusControl),
          side: BorderSide(color: t.line),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: EnjoyPressable(
                  onTap: onToggle,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        expanded
                            ? EnjoyIcons.chevronDown
                            : EnjoyIcons.chevronRightDirectional,
                        size: 14,
                        color: t.ink2,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          l10n.craftDraftRawToggle,
                          overflow: TextOverflow.ellipsis,
                          style: tt.labelMedium?.copyWith(color: t.ink2),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (onUseRaw != null)
                EnjoyButton.ghost(
                  size: EnjoyButtonSize.small,
                  onPressed: enabled ? onUseRaw : null,
                  child: Text(l10n.craftDraftUseRaw),
                ),
            ],
          ),
          if (expanded) ...[
            Divider(color: t.line, height: t.space12),
            Text(
              rawText,
              key: rawTextKey,
              style: tt.bodySmall?.copyWith(color: t.ink3, height: 1.45),
            ),
          ],
        ],
      ),
    );
  }
}

class CraftContextNoteEditor extends StatelessWidget {
  const CraftContextNoteEditor({
    required this.controller,
    required this.chips,
    required this.enabled,
    super.key,
  });

  final TextEditingController controller;
  final List<String> chips;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context)!;
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final note = value.text;
        final activeTokens = {
          for (final part in note.split(RegExp(r'[,，]')))
            if (part.trim().isNotEmpty) part.trim().toLowerCase(),
        };
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.craftContextNoteLabel,
                    style: tt.labelMedium?.copyWith(
                      color: t.ink2,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  '${note.length}/$craftMaxContextNoteChars',
                  style: enjoyMonoStyle(context, size: 11, color: t.ink3),
                ),
              ],
            ),
            SizedBox(height: t.space8),
            Wrap(
              spacing: t.space8,
              runSpacing: t.space8,
              children: [
                for (final chip in chips)
                  EnjoyPressable(
                    onTap: enabled
                        ? () {
                            final next = toggleCraftContextChip(note, chip);
                            controller.value = TextEditingValue(
                              text: next,
                              selection: TextSelection.collapsed(
                                offset: next.length,
                              ),
                            );
                          }
                        : null,
                    borderRadius: BorderRadius.circular(t.radiusFull),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: ShapeDecoration(
                        color: activeTokens.contains(chip.toLowerCase())
                            ? t.brandSoft
                            : t.paper,
                        shape: StadiumBorder(
                          side: BorderSide(
                            color: activeTokens.contains(chip.toLowerCase())
                                ? t.brandInk
                                : t.line,
                          ),
                        ),
                      ),
                      child: Text(
                        chip,
                        style: tt.labelSmall?.copyWith(
                          color: activeTokens.contains(chip.toLowerCase())
                              ? t.brandInk
                              : t.ink2,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            SizedBox(height: t.space8),
            TextField(
              key: const ValueKey('craft-context-note-input'),
              controller: controller,
              enabled: enabled,
              maxLength: craftMaxContextNoteChars,
              decoration: InputDecoration(
                hintText: l10n.craftContextNotePlaceholder,
                counterText: '',
                filled: true,
                fillColor: t.ground,
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(t.radiusControl),
                  borderSide: BorderSide(color: t.line),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class CraftDraftCreditEstimateBar extends StatelessWidget {
  const CraftDraftCreditEstimateBar({
    required this.draft,
    required this.isLong,
    super.key,
  });

  final CraftPreparedDraft draft;
  final bool isLong;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context)!;
    final est = draft.estimatedCredits;
    if (!isLong && est.card == null) return const SizedBox.shrink();

    return Container(
      key: const ValueKey('craft-draft-credit-estimates'),
      padding: EdgeInsets.symmetric(horizontal: t.space12, vertical: t.space8),
      decoration: ShapeDecoration(
        color: t.paper,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(t.radiusControl),
          side: BorderSide(color: t.line),
        ),
      ),
      child: Wrap(
        spacing: t.space16,
        runSpacing: t.space4,
        children: [
          if (!isLong && est.card != null)
            Text(
              l10n.craftEstimateCardCredits(est.card!),
              style: tt.bodySmall?.copyWith(color: t.ink2),
            ),
          if (isLong) ...[
            Text(
              l10n.craftEstimateLibraryCredits(est.libraryAudio),
              style: tt.bodySmall?.copyWith(color: t.ink2),
            ),
            Text(
              l10n.craftEstimateExtractCredits(est.extractCards),
              style: tt.bodySmall?.copyWith(color: t.ink2),
            ),
          ],
        ],
      ),
    );
  }
}
