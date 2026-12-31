/// Source prompt and optional context-note header inside a Craft entry card.
library;

import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class CraftEntrySourceHeader extends StatelessWidget {
  const CraftEntrySourceHeader({required this.entry, super.key});

  final CraftEntryModel entry;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context)!;
    final contextNote = entry.contextNote?.trim() ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (entry.inputMode == CraftInputMode.l2Polish) ...[
              Container(
                margin: const EdgeInsetsDirectional.only(top: 1, end: 6),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: ShapeDecoration(
                  color: t.brandSoft,
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(t.radiusXs),
                  ),
                ),
                child: Text(
                  l10n.craftUpgradeDiffLabel,
                  style: tt.labelSmall?.copyWith(
                    color: t.brandInk,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ] else if (entry.inputKind == CraftInputKind.voice) ...[
              Padding(
                padding: const EdgeInsetsDirectional.only(top: 2, end: 6),
                child: Icon(EnjoyIcons.mic, size: 13, color: t.ink3),
              ),
            ],
            Expanded(
              child: Text(
                entry.sourceText,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: tt.bodySmall?.copyWith(
                  color: t.ink3,
                  decoration: entry.inputMode == CraftInputMode.l2Polish
                      ? TextDecoration.lineThrough
                      : null,
                ),
              ),
            ),
          ],
        ),
        if (contextNote.isNotEmpty) ...[
          const SizedBox(height: 6),
          Container(
            key: ValueKey('craft-context-note-${entry.id}'),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: ShapeDecoration(
              color: t.sunk,
              shape: const StadiumBorder(),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(EnjoyIcons.tag, size: 11, color: t.ink3),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    contextNote,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tt.labelSmall?.copyWith(color: t.ink2),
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
