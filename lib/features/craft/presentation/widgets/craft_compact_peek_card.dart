/// Compact peek row shown for an unfocused Craft entry card.
library;

import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

class CraftCompactPeekCard extends StatelessWidget {
  const CraftCompactPeekCard({
    required this.entry,
    required this.onTap,
    required this.onPlay,
    super.key,
  });

  final CraftEntryModel entry;
  final VoidCallback onTap;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context)!;
    return EnjoyPressable(
      onTap: onTap,
      borderRadius: BorderRadius.circular(t.radiusCard),
      child: EnjoyCard(
        elevated: false,
        radius: t.radiusCard,
        padding: EdgeInsets.symmetric(
          horizontal: t.space16,
          vertical: t.space12,
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (entry.inputMode == CraftInputMode.l2Polish) ...[
                        Container(
                          margin: const EdgeInsetsDirectional.only(end: 6),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1,
                          ),
                          decoration: ShapeDecoration(
                            color: t.brandSoft,
                            shape: RoundedSuperellipseBorder(
                              borderRadius: BorderRadius.circular(t.radiusXs),
                            ),
                          ),
                          child: Text(
                            l10n.craftUpgradeDiffLabel,
                            style: tt.labelSmall?.copyWith(
                              fontSize: 10,
                              color: t.brandInk,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                      Expanded(
                        child: Text(
                          entry.sourceText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: tt.bodySmall?.copyWith(color: t.ink3),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    entry.activeText,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: enjoyDisplayStyle(
                      context,
                      size: 17,
                      color: t.ink,
                      height: 1.32,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(width: t.space12),
            if (entry.bestPronunciationScore != null) ...[
              Text(
                '${entry.bestPronunciationScore!.round()}',
                style: enjoyMonoStyle(
                  context,
                  size: 12.5,
                  weight: FontWeight.w600,
                  color: t.ink3,
                ),
              ),
              SizedBox(width: t.space8),
            ],
            EnjoyPressable(
              onTap: onPlay,
              borderRadius: BorderRadius.circular(18),
              pressedScale: 0.94,
              semanticsLabel: l10n.play,
              child: Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: t.originalSoft,
                  shape: BoxShape.circle,
                ),
                child: Icon(EnjoyIcons.play, size: 14, color: t.originalInk),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
