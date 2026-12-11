/// Progress banner shown while Daily Echo steps through today's entries.
library;

import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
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
    final progress = total > 0 ? (current / total).clamp(0.0, 1.0) : 0.0;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: t.space12, vertical: t.space8),
      decoration: ShapeDecoration(
        color: t.youSoft,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(t.radiusTile),
          side: BorderSide(color: t.youLine),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(EnjoyIcons.repeat, size: 15, color: t.youInk),
              SizedBox(width: t.space8),
              Expanded(
                child: Text(
                  l10n.craftDailyEchoProgress(current, total),
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: t.youInk,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              EnjoyButton.secondary(
                size: EnjoyButtonSize.small,
                onPressed: onNext,
                child: Text(l10n.craftDailyEchoNext),
              ),
              const SizedBox(width: 4),
              EnjoyIconButton(
                icon: EnjoyIcons.close,
                tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                variant: EnjoyButtonVariant.ghost,
                size: 32,
                onPressed: onStop,
              ),
            ],
          ),
          SizedBox(height: t.space8),
          ClipRRect(
            borderRadius: BorderRadius.circular(t.radiusFull),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 4,
              color: t.you,
              backgroundColor: t.you.withValues(alpha: 0.16),
            ),
          ),
        ],
      ),
    );
  }
}
