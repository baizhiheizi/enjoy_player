/// Progress banner shown while Daily Echo steps through today's entries.
library;

import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

class CraftDailyEchoBanner extends StatelessWidget {
  const CraftDailyEchoBanner({
    required this.current,
    required this.total,
    required this.onNext,
    required this.onStop,
    super.key,
  });

  final int current;
  final int total;
  final VoidCallback onNext;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    return EnjoyCard(
      elevated: false,
      color: t.brandSoft,
      padding: EdgeInsets.symmetric(horizontal: t.space12, vertical: t.space8),
      child: Row(
        children: [
          Icon(EnjoyIcons.repeat, size: 16, color: t.brandInk),
          SizedBox(width: t.space8),
          Expanded(
            child: Text(
              l10n.craftDailyEchoProgress(current, total),
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: t.brandInk,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          EnjoyButton.secondary(
            size: EnjoyButtonSize.small,
            onPressed: onNext,
            child: Text(l10n.craftDailyEchoNext),
          ),
          const SizedBox(width: 6),
          EnjoyIconButton(
            icon: EnjoyIcons.close,
            tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
            onPressed: onStop,
          ),
        ],
      ),
    );
  }
}
