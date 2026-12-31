/// Compact banner shown when Craft is opened contextually from the player.
library;

import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:enjoy_player/domain/craft_route.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class CraftPlayerReturnBanner extends StatelessWidget {
  const CraftPlayerReturnBanner({
    required this.returnContext,
    required this.onReturnToPlayer,
    this.onUseQuote,
    this.showBackAction = true,
    super.key,
  });

  final CraftReturnContext returnContext;
  final VoidCallback onReturnToPlayer;
  final ValueChanged<String>? onUseQuote;
  final bool showBackAction;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final quote = returnContext.normalizedQuote;
    final lineNumber = returnContext.lineIndex == null
        ? null
        : returnContext.lineIndex! + 1;

    return EnjoyCard(
      color: t.originalSoft,
      elevated: false,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: t.space12,
          vertical: t.space12,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(EnjoyIcons.subtitles, size: 16, color: t.originalInk),
                SizedBox(width: t.space8),
                Expanded(
                  child: Text(
                    lineNumber == null
                        ? l10n.craftFromPlayerLabel
                        : l10n.craftFromPlayerLine(lineNumber),
                    style: tt.labelMedium?.copyWith(
                      color: t.originalInk,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (showBackAction)
                  EnjoyButton.ghost(
                    size: EnjoyButtonSize.small,
                    icon: EnjoyIcons.backDirectional,
                    onPressed: onReturnToPlayer,
                    child: Text(l10n.craftBackToPlayer),
                  ),
              ],
            ),
            if (quote.isNotEmpty) ...[
              SizedBox(height: t.space8),
              Text(
                '“$quote”',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: tt.bodyMedium?.copyWith(color: t.ink),
              ),
              if (onUseQuote != null) ...[
                SizedBox(height: t.space8),
                EnjoyButton.secondary(
                  size: EnjoyButtonSize.small,
                  icon: EnjoyIcons.pencil,
                  onPressed: () => onUseQuote!(quote),
                  child: Text(l10n.craftUseBorrowedLine),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
