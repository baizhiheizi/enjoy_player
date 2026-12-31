/// Paid-tier (Lite / Pro) card for the tier catalog: interval-aware pricing,
/// badges, CTA, and the Pro highlight border frame.
library;

import 'package:enjoy_player/core/format/cached_number_format.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_avatar.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/domain/subscription_tier.dart';
import 'package:enjoy_player/features/subscription/domain/catalog_interval.dart';
import 'package:enjoy_player/features/subscription/domain/iap_catalog.dart';
import 'package:enjoy_player/features/subscription/domain/subscription_plan.dart';
import 'package:enjoy_player/features/subscription/domain/subscription_status.dart';
import 'package:enjoy_player/features/subscription/presentation/widgets/purchase_amount_format.dart';
import 'package:enjoy_player/features/subscription/presentation/widgets/tier_catalog_features.dart';
import 'package:enjoy_player/features/subscription/presentation/widgets/tier_catalog_plan_lookup.dart';
import 'package:enjoy_player/features/subscription/presentation/widgets/tier_catalog_scaffold.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:material_ui/material_ui.dart';

class TierPaidCard extends StatelessWidget {
  const TierPaidCard({
    required this.expand,
    required this.tier,
    required this.plans,
    required this.interval,
    required this.isCurrent,
    required this.isLowerThanCurrent,
    required this.onChoose,
    this.storeMode = false,
    this.storeProducts = const <String, ProductDetails>{},
    this.storeDisabled = false,
    super.key,
  });

  final bool expand;
  final SubscriptionTier tier;
  final List<SubscriptionPlan> plans;
  final CatalogInterval interval;
  final bool isCurrent;
  final bool isLowerThanCurrent;
  final VoidCallback onChoose;
  final bool storeMode;
  final Map<String, ProductDetails> storeProducts;
  final bool storeDisabled;

  bool get _isLite => tier == SubscriptionTier.lite;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;

    final locale = Localizations.localeOf(context).toString();
    final selectedPlan = storeMode
        ? null
        : resolveCatalogPlan(plans, interval, tier);
    final fallbackPlan = storeMode
        ? null
        : resolveCatalogPlan(plans, CatalogInterval.month, tier);
    final resolved = selectedPlan ?? fallbackPlan;
    final storeSku = storeMode ? iapProductIdForPlan(tier, interval) : null;
    final storeProduct = storeSku != null ? storeProducts[storeSku] : null;
    final formattedAmount = storeMode
        ? storeProduct?.price
        : resolved != null
        ? formatCurrencyAmount(
            resolved.amount,
            currency: resolved.currency,
            locale: locale,
          )
        : null;
    final resolvedInterval = storeMode
        ? interval
        : resolved != null
        ? catalogIntervalFromString(resolved.interval)
        : interval;
    final unitLabel = resolvedInterval == CatalogInterval.year
        ? l10n.subscriptionTierCatalogPerYear
        : l10n.subscriptionTierCatalogPerMonth;

    final num? rawAmount = storeMode
        ? storeProduct?.rawPrice
        : resolved?.amount;
    final currencyCode = storeMode
        ? storeProduct?.currencyCode
        : resolved?.currency;
    final monthlyEquivLine =
        resolvedInterval == CatalogInterval.year &&
            rawAmount != null &&
            rawAmount > 0
        ? l10n.subscriptionTierCatalogMonthlyEquivalent(
            formatCurrencyAmount(
              rawAmount / 12,
              currency: currencyCode,
              locale: locale,
            ),
          )
        : null;

    final tierName = _isLite
        ? l10n.subscriptionTierLiteName
        : l10n.subscriptionTierProName;
    final tierDescription = _isLite
        ? l10n.subscriptionTierLiteDescription
        : l10n.subscriptionTierProDescription;
    final number = cachedDecimalPattern(locale);
    final freeLimit = dailyCreditsLimitForTier(SubscriptionTier.free);
    final limit = resolved?.dailyCredits ?? dailyCreditsLimitForTier(tier);
    final multiplier = freeLimit > 0 ? (limit / freeLimit).round() : 0;
    final dailyCredits = multiplier > 1
        ? l10n.subscriptionTierDailyCreditsWithMultiplier(
            number.format(limit),
            number.format(multiplier),
          )
        : l10n.subscriptionTierDailyCredits(number.format(limit));

    final ctaLabel = isCurrent
        ? (_isLite
              ? l10n.subscriptionTierCatalogExtendLite
              : l10n.subscriptionTierCatalogExtendPro)
        : (_isLite
              ? l10n.subscriptionTierCatalogChooseLite
              : l10n.subscriptionTierCatalogChoosePro);
    final ctaEnabled = storeMode
        ? !storeDisabled && storeProduct != null
        : !isLowerThanCurrent && resolved != null;
    final ctaLabelActual = !storeMode && isLowerThanCurrent
        ? l10n.subscriptionTierCatalogNotSelected
        : ctaLabel;

    final Widget? badges;
    if (isCurrent) {
      badges = EnjoyTierBadge(
        label: l10n.subscriptionCurrentPlan,
        color: t.brandSoft,
        textColor: t.brandInk,
        padding: kCatalogPillPadding,
      );
    } else if (!_isLite) {
      badges = EnjoyTierBadge(
        label: l10n.subscriptionTierCatalogRecommended,
        leading: EnjoyIcons.sparkleFill,
        padding: kCatalogPillPadding,
      );
    } else {
      badges = null;
    }

    final price = Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Flexible(
          child: formattedAmount != null
              ? FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    formattedAmount,
                    maxLines: 1,
                    softWrap: false,
                    style: enjoyDisplayStyle(
                      context,
                      size: kTierPriceSize,
                      color: t.ink,
                      height: 1,
                    ),
                  ),
                )
              : SizedBox(
                  width: 72,
                  height: 28,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: t.sunk,
                      borderRadius: BorderRadius.circular(t.radiusSm),
                    ),
                  ),
                ),
        ),
        SizedBox(width: t.space4),
        Padding(
          padding: const EdgeInsets.only(bottom: 3),
          child: Text(
            '/ $unitLabel',
            maxLines: 1,
            style: tt.bodyMedium?.copyWith(color: t.ink3),
          ),
        ),
      ],
    );

    final Widget cta;
    if (!_isLite) {
      cta = EnjoyButton.brand(
        expand: true,
        onPressed: ctaEnabled ? onChoose : null,
        child: Text(ctaLabelActual),
      );
    } else if (ctaEnabled) {
      cta = EnjoyButton.primary(
        expand: true,
        onPressed: onChoose,
        child: Text(ctaLabelActual),
      );
    } else {
      cta = EnjoyButton.secondary(
        expand: true,
        onPressed: null,
        child: Text(ctaLabelActual),
      );
    }

    final inner = TierCardScaffold(
      expand: expand,
      elevated: _isLite,
      badges: badges,
      title: tierName,
      description: tierDescription,
      price: price,
      dailyCredits: dailyCredits,
      intervalLine: monthlyEquivLine,
      features: paidTierFeatures(l10n),
      emphasizeFeatures: !_isLite,
      cta: cta,
    );

    if (!_isLite) {
      return DecoratedBox(
        decoration: ShapeDecoration(
          gradient: t.logo,
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(t.radiusCard + 2),
          ),
          shadows: t.shadowLift,
        ),
        child: Padding(padding: const EdgeInsets.all(1.5), child: inner),
      );
    }
    return inner;
  }
}
