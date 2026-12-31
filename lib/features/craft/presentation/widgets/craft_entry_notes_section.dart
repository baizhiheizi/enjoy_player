/// Collapsible key-notes section for a Craft entry card.
library;

import 'dart:async';

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class CraftEntryNotesSection extends StatelessWidget {
  const CraftEntryNotesSection({
    required this.entry,
    required this.expanded,
    required this.savedPhrases,
    required this.onToggleExpanded,
    required this.onSaveChunk,
    super.key,
  });

  final CraftEntryModel entry;
  final bool expanded;
  final Set<String> savedPhrases;
  final VoidCallback onToggleExpanded;
  final Future<void> Function(CraftHighlight highlight) onSaveChunk;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context)!;
    final tipText = entry.tip?.trim() ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(height: t.space12),
        Divider(height: 1, color: t.line),
        const SizedBox(height: 8),
        EnjoyPressable(
          onTap: onToggleExpanded,
          borderRadius: BorderRadius.circular(t.radiusXs),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    entry.highlights.isNotEmpty
                        ? l10n.craftNotesToggleLabel(entry.highlights.length)
                        : l10n.craftNotesTipHeader,
                    style: tt.labelMedium?.copyWith(
                      color: t.ink3,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Icon(
                  expanded ? EnjoyIcons.chevronUp : EnjoyIcons.chevronDown,
                  size: 14,
                  color: t.ink3,
                ),
              ],
            ),
          ),
        ),
        if (expanded) ...[
          SizedBox(height: t.space8),
          for (final h in entry.highlights) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: h.phrase,
                              style: tt.bodySmall?.copyWith(
                                color: t.ink,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (h.note.isNotEmpty)
                              TextSpan(
                                text: ' · ${h.note}',
                                style: tt.bodySmall?.copyWith(
                                  color: t.ink2,
                                  height: 1.4,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: t.space8),
                  _ChunkSavePill(
                    saved: savedPhrases.contains(h.phrase),
                    onTap: () => unawaited(onSaveChunk(h)),
                  ),
                ],
              ),
            ),
          ],
          if (tipText.isNotEmpty)
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: t.space12,
                vertical: t.space8,
              ),
              decoration: ShapeDecoration(
                color: t.ground,
                shape: RoundedSuperellipseBorder(
                  borderRadius: BorderRadius.circular(t.radiusControl),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Icon(EnjoyIcons.lightbulb, size: 14, color: t.ink3),
                  ),
                  SizedBox(width: t.space8),
                  Expanded(
                    child: Text(
                      tipText,
                      style: tt.bodySmall?.copyWith(
                        color: t.ink2,
                        height: 1.45,
                      ),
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

class _ChunkSavePill extends StatelessWidget {
  const _ChunkSavePill({required this.saved, required this.onTap});

  final bool saved;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context)!;
    final foreground = saved ? t.ink3 : t.brandInk;
    return Tooltip(
      message: l10n.craftChunkSaveHint,
      child: EnjoyPressable(
        onTap: onTap,
        borderRadius: BorderRadius.circular(t.radiusFull),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 28),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: ShapeDecoration(
                color: saved ? t.sunk : t.brandSoft,
                shape: const StadiumBorder(),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    saved ? EnjoyIcons.check : EnjoyIcons.add,
                    size: 12,
                    color: foreground,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    saved
                        ? l10n.craftChunkSavedAction
                        : l10n.craftSaveChunkAction,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: foreground,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
