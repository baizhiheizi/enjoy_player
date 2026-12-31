/// Tier catalog: unified Free / Lite / Pro selection with a Monthly / Yearly toggle.
///
/// Replaces the previous free-vs-Pro comparison layout that lived in the
/// subscription screen. The Free card is read-only — it always reflects the
/// user's current tier when applicable. The Lite and Pro cards expose an
/// [onChoosePaid] callback that the host page wires up to the unified
/// purchase modal (auto-renew primary, prepaid secondary).
///
/// **Pricing is sourced from the catalog endpoint** (`GET /api/v1/subscriptions/plans`).
/// When a plan has not loaded yet, the price line renders a skeleton rather
/// than a hardcoded fallback — the Rails API is the single source of truth.
library;

import 'dart:async';

import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/skeleton.dart';
import 'package:enjoy_player/domain/subscription_tier.dart';
import 'package:enjoy_player/features/subscription/application/membership_actions.dart';
import 'package:enjoy_player/features/subscription/application/store_iap_controller.dart';
import 'package:enjoy_player/features/subscription/application/subscription_plans_provider.dart';
import 'package:enjoy_player/features/subscription/domain/catalog_interval.dart';
import 'package:enjoy_player/features/subscription/domain/iap_catalog.dart';
import 'package:enjoy_player/features/subscription/domain/subscription_plan.dart';
import 'package:enjoy_player/features/subscription/domain/subscription_status.dart';
import 'package:enjoy_player/features/subscription/presentation/credits_failure_actions.dart';
import 'package:enjoy_player/features/subscription/presentation/widgets/plans_unavailable_view.dart';
import 'package:enjoy_player/features/subscription/presentation/widgets/store_compliance_footer.dart';
import 'package:enjoy_player/features/subscription/presentation/widgets/tier_catalog_free_card.dart';
import 'package:enjoy_player/features/subscription/presentation/widgets/tier_catalog_interval_toggle.dart';
import 'package:enjoy_player/features/subscription/presentation/widgets/tier_catalog_paid_card.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:material_ui/material_ui.dart';

export 'package:enjoy_player/features/subscription/domain/catalog_interval.dart'
    show CatalogInterval, catalogIntervalFromString, catalogIntervalWire;
export 'package:enjoy_player/features/subscription/presentation/widgets/tier_catalog_plan_lookup.dart'
    show resolveCatalogPlan;

int? _savingsPercentFromAmounts(num? monthlyAmount, num? yearlyAmount) {
  if (monthlyAmount == null || yearlyAmount == null) return null;
  if (monthlyAmount <= 0 || yearlyAmount <= 0) return null;
  final monthlyAnnual = monthlyAmount * 12;
  if (monthlyAnnual <= 0) return null;
  final ratio = 1 - (yearlyAmount / monthlyAnnual);
  if (ratio.isNaN || ratio.isInfinite) return null;
  final pct = (ratio * 100).round();
  return pct <= 0 ? null : pct;
}

/// Approximate savings percentage when paying yearly vs monthly for a tier.
///
/// Returns the integer percentage (e.g. `17` for a 17% saving) or `null` when
/// the inputs are missing or non-positive.
int? _savingsPercentForTier(List<SubscriptionPlan> plans, String tier) {
  SubscriptionPlan? monthly;
  SubscriptionPlan? yearly;
  for (final plan in plans) {
    if (plan.tier != tier) continue;
    if (plan.isYearly) {
      yearly = plan;
    } else if (plan.isMonthly) {
      monthly = plan;
    }
  }
  return _savingsPercentFromAmounts(monthly?.amount, yearly?.amount);
}

int? _savingsPercentForStoreTier(
  Map<String, ProductDetails> products,
  SubscriptionTier tier,
) {
  final monthlyId = iapProductIdForPlan(tier, CatalogInterval.month);
  final yearlyId = iapProductIdForPlan(tier, CatalogInterval.year);
  if (monthlyId == null || yearlyId == null) return null;
  return _savingsPercentFromAmounts(
    products[monthlyId]?.rawPrice,
    products[yearlyId]?.rawPrice,
  );
}

class TierCatalog extends ConsumerStatefulWidget {
  const TierCatalog({required this.status, this.onChoosePaid, super.key});

  final SubscriptionStatus status;

  /// Fired when the user taps a paid tier's CTA (Lite or Pro). The host wires
  /// this to the unified purchase modal (auto-renew primary, prepaid secondary).
  final void Function(SubscriptionTier tier, CatalogInterval interval)?
  onChoosePaid;

  @override
  ConsumerState<TierCatalog> createState() => _TierCatalogState();
}

class _TierCatalogState extends ConsumerState<TierCatalog> {
  CatalogInterval _interval = CatalogInterval.year;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final storeMode = MembershipActions.current().storeIap;

    if (!storeMode &&
        (widget.status.hasActiveAutoRenewPlan ||
            widget.status.hasActiveStoreManagedPlan)) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.subscriptionChoosePlan,
          style: enjoyDisplayStyle(
            context,
            size: 30,
            color: Theme.of(context).colorScheme.onSurface,
            height: 1.15,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          l10n.subscriptionTierCatalogDescription,
          style: tt.bodyMedium?.copyWith(color: t.ink3),
        ),
        SizedBox(height: t.space20),
        if (storeMode)
          ref
              .watch(storeProductsProvider)
              .when(
                data: (products) {
                  final hasSubscriptionSku = kIapSubscriptionSkus.any(
                    (sku) => products.containsKey(sku.productId),
                  );
                  if (!hasSubscriptionSku) {
                    return _buildStoreUnavailable(t.space16);
                  }
                  return _buildContent(
                    context,
                    plans: const <SubscriptionPlan>[],
                    storeMode: true,
                    storeProducts: products,
                  );
                },
                loading: () => const _TierCatalogLoadingSkeleton(),
                error: (_, _) => _buildStoreUnavailable(t.space16),
              )
        else
          ref
              .watch(subscriptionPlansProvider)
              .when(
                data: (plans) => _buildContent(
                  context,
                  plans: plans,
                  storeMode: false,
                  storeProducts: const <String, ProductDetails>{},
                ),
                loading: () => const _TierCatalogLoadingSkeleton(),
                error: (_, _) => PlansUnavailableView(
                  onRetry: () => ref.invalidate(subscriptionPlansProvider),
                ),
              ),
      ],
    );
  }

  Widget _buildStoreUnavailable(double gap) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PlansUnavailableView(
          onRetry: () => ref.invalidate(storeProductsProvider),
        ),
        SizedBox(height: gap),
        const StoreComplianceFooter(),
      ],
    );
  }

  Widget _buildContent(
    BuildContext context, {
    required List<SubscriptionPlan> plans,
    required bool storeMode,
    required Map<String, ProductDetails> storeProducts,
  }) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final storeBusy =
        storeMode && ref.watch(storeIapCtrlProvider.select((s) => s.busy));
    final hasActiveStripeConflict =
        storeMode &&
        widget.status.hasActiveAutoRenewPlan &&
        !widget.status.isStoreManaged;

    final liteSavings = storeMode
        ? _savingsPercentForStoreTier(storeProducts, SubscriptionTier.lite)
        : _savingsPercentForTier(plans, 'lite');
    final proSavings = storeMode
        ? _savingsPercentForStoreTier(storeProducts, SubscriptionTier.pro)
        : _savingsPercentForTier(plans, 'pro');
    final savingsPercent = proSavings ?? liteSavings;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (hasActiveStripeConflict) ...[
          const StoreStripeConflictBanner(),
          SizedBox(height: t.space16),
        ],
        TierIntervalToggle(
          value: _interval,
          onChanged: (v) => setState(() => _interval = v),
          yearlyLabel: l10n.subscriptionAutoRenewYearly,
          monthlyLabel: l10n.subscriptionAutoRenewMonthly,
          savingsLabel:
              _interval == CatalogInterval.year && savingsPercent != null
              ? l10n.subscriptionTierCatalogIntervalYearSavings(
                  '$savingsPercent',
                )
              : null,
        ),
        SizedBox(height: t.space20),
        LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 720;
            final effectiveTier = widget.status.effectiveTier;
            final freeCard = TierFreeCard(
              expand: wide,
              isCurrent: effectiveTier == SubscriptionTier.free,
            );
            final liteCard = TierPaidCard(
              expand: wide,
              tier: SubscriptionTier.lite,
              plans: plans,
              interval: _interval,
              isCurrent: effectiveTier == SubscriptionTier.lite,
              isLowerThanCurrent: effectiveTier == SubscriptionTier.pro,
              storeMode: storeMode,
              storeProducts: storeProducts,
              storeDisabled: storeBusy || hasActiveStripeConflict,
              onChoose: () => _onChoosePaid(
                SubscriptionTier.lite,
                storeMode,
                storeProducts,
              ),
            );
            final proCard = TierPaidCard(
              expand: wide,
              tier: SubscriptionTier.pro,
              plans: plans,
              interval: _interval,
              isCurrent: effectiveTier == SubscriptionTier.pro,
              isLowerThanCurrent: false,
              storeMode: storeMode,
              storeProducts: storeProducts,
              storeDisabled: storeBusy || hasActiveStripeConflict,
              onChoose: () =>
                  _onChoosePaid(SubscriptionTier.pro, storeMode, storeProducts),
            );
            if (wide) {
              return IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: freeCard),
                    SizedBox(width: t.space12),
                    Expanded(child: liteCard),
                    SizedBox(width: t.space12),
                    Expanded(child: proCard),
                  ],
                ),
              );
            }
            return Column(
              children: [
                proCard,
                SizedBox(height: t.space16),
                liteCard,
                SizedBox(height: t.space16),
                freeCard,
              ],
            );
          },
        ),
        if (storeMode) ...[
          SizedBox(height: t.space16),
          const StoreComplianceFooter(),
        ] else ...[
          SizedBox(height: t.space12),
          Text(
            l10n.subscriptionAutoRenewProvider('Stripe'),
            textAlign: TextAlign.center,
            style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
          ),
        ],
      ],
    );
  }

  void _onChoosePaid(
    SubscriptionTier tier,
    bool storeMode,
    Map<String, ProductDetails> storeProducts,
  ) {
    if (!storeMode) {
      widget.onChoosePaid?.call(tier, _interval);
      return;
    }
    final sku = iapProductIdForPlan(tier, _interval);
    final product = sku != null ? storeProducts[sku] : null;
    if (product == null) return;
    unawaited(_purchaseStoreProduct(product));
  }

  Future<void> _purchaseStoreProduct(ProductDetails product) async {
    final l10n = AppLocalizations.of(context)!;
    try {
      await ref
          .read(storeIapCtrlProvider.notifier)
          .purchaseSubscription(product: product);
    } catch (e) {
      if (!mounted) return;
      showPurchaseErrorNotice(
        context,
        e,
        l10n,
        fallback: l10n.subscriptionPurchaseFailed,
        conflictFallback: l10n.subscriptionStoreConflictStripeActive,
      );
    }
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(DiagnosticsProperty<CatalogInterval>('interval', _interval));
  }
}

class _TierCatalogLoadingSkeleton extends StatelessWidget {
  const _TierCatalogLoadingSkeleton();

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    return SkeletonTickerHost(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 720;
          Widget tile() => Skeleton.line(
            width: double.infinity,
            height: 260,
            borderRadius: BorderRadius.circular(t.radiusCard),
          );
          if (wide) {
            return Row(
              children: [
                Expanded(child: tile()),
                SizedBox(width: t.space12),
                Expanded(child: tile()),
                SizedBox(width: t.space12),
                Expanded(child: tile()),
              ],
            );
          }
          return Column(
            children: [
              tile(),
              SizedBox(height: t.space16),
              tile(),
            ],
          );
        },
      ),
    );
  }
}
