/// Profile Credits today card.
library;

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import 'package:enjoy_player/core/format/cached_number_format.dart';
import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/routing/route_paths.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/editorial_header.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/credits/domain/credits_thresholds.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

class ProfileCreditsCard extends StatelessWidget {
  const ProfileCreditsCard({
    super.key,
    required this.used,
    required this.limit,
    required this.permanent,
    this.tier,
  });

  final int? used;
  final int limit;
  final int? permanent;
  final SubscriptionTier? tier;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final number = cachedDecimalPattern(locale);
    final fraction = creditsUsedFraction(used: used, limit: limit);
    final isLow = creditsLow(used: used, limit: limit);
    final upgradeVisible = isLow && tier == SubscriptionTier.free;
    final extra = permanent;
    return EnjoyCard(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(child: EnjoyOverline(l10n.profileCreditsToday)),
                if (upgradeVisible) ...[
                  EnjoyButton.brand(
                    size: EnjoyButtonSize.small,
                    onPressed: () => context.push(kSubscriptionRoutePath),
                    child: Text(l10n.subscriptionUpgradeShort),
                  ),
                  const SizedBox(width: 12),
                ],
                EnjoyPressable(
                  onTap: () => context.push(kCreditsRoutePath),
                  showHoverWash: false,
                  child: Text(
                    l10n.profileCreditsUsageLink,
                    style: tt.labelMedium?.copyWith(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: t.brandInk,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: used == null ? '—' : number.format(used)),
                  TextSpan(
                    text: ' / ${number.format(limit)}',
                    style: tt.bodyMedium?.copyWith(fontSize: 14, color: t.ink3),
                  ),
                ],
              ),
              style: enjoyDisplayStyle(
                context,
                size: 32,
                color: t.ink,
                height: 1,
              ),
            ),
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: SizedBox(
                height: 8,
                child: Stack(
                  children: [
                    Positioned.fill(child: ColoredBox(color: t.sunk)),
                    FractionallySizedBox(
                      widthFactor: fraction,
                      heightFactor: 1,
                      child: DecoratedBox(
                        decoration: isLow
                            ? BoxDecoration(
                                color: t.danger,
                                borderRadius: BorderRadius.circular(4),
                              )
                            : BoxDecoration(
                                gradient: t.logo,
                                borderRadius: BorderRadius.circular(4),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              isLow
                  ? l10n.profileCreditsRunningLow
                  : extra != null && extra > 0
                  ? l10n.profileCreditsResetsWithPermanent(number.format(extra))
                  : l10n.profileCreditsResetsDaily,
              style: tt.bodySmall?.copyWith(
                fontSize: 12.5,
                color: isLow ? t.danger : t.ink3,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
