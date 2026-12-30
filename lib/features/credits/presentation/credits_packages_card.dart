/// Credits packages card (the `Credits` board): one-time permanent credits,
/// a brandSoft available chip, and a row of package tiles with Buy buttons.
library;

import 'dart:async';

import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:enjoy_player/core/format/cached_number_format.dart';

import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/features/subscription/application/membership_actions.dart';
import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_pill_badge.dart';
import 'package:enjoy_player/features/credits/application/credits_packages_provider.dart';
import 'package:enjoy_player/features/credits/application/credits_summary_provider.dart';
import 'package:enjoy_player/features/credits/domain/credits_package.dart';
import 'package:enjoy_player/features/subscription/application/store_iap_controller.dart';
import 'package:enjoy_player/features/subscription/domain/iap_catalog.dart';
import 'package:enjoy_player/features/subscription/presentation/credits_failure_actions.dart';
import 'package:enjoy_player/features/subscription/presentation/widgets/mobile_purchase_unavailable.dart';
import 'package:enjoy_player/features/subscription/presentation/widgets/plans_unavailable_view.dart';
import 'package:enjoy_player/features/subscription/presentation/widgets/purchase_amount_format.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

class CreditsPackagesCard extends ConsumerWidget {
  const CreditsPackagesCard({super.key});

  Future<void> _buy(
    BuildContext context,
    WidgetRef ref,
    CreditsPackage pkg,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    if (await guardMobilePurchase(context)) return;
    if (!context.mounted) return;

    final locale = Localizations.localeOf(context).toString();
    final creditsLabel = cachedDecimalPattern(locale).format(pkg.credits);
    final priceLabel = formatCurrencyAmountString(
      pkg.amount,
      currency: pkg.currency,
      locale: locale,
    );
    final confirmed = await showEnjoyConfirmDialog(
      context: context,
      title: l10n.creditsPackageConfirmTitle,
      message: l10n.creditsPackageConfirmMessage(priceLabel, creditsLabel),
      confirmLabel: l10n.creditsPackageConfirmAction,
    );
    if (confirmed != true || !context.mounted) return;

    try {
      final result = await ref
          .read(creditsPackagePurchaseCtrlProvider.notifier)
          .purchaseExternal(packageId: pkg.id, expectedCredits: pkg.credits);
      if (!context.mounted || result == null) return;
      AppNotice.info(context, l10n.subscriptionRedirectingToPayment);
    } catch (e) {
      if (!context.mounted) return;
      showPurchaseErrorNotice(
        context,
        e,
        l10n,
        fallback: l10n.creditsPackagePurchaseFailed,
      );
    }
  }

  Future<void> _buyStore(
    BuildContext context,
    WidgetRef ref,
    IapConsumableSku sku,
    ProductDetails product,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).toString();
    final creditsLabel = cachedDecimalPattern(locale).format(sku.credits);
    final confirmed = await showEnjoyConfirmDialog(
      context: context,
      title: l10n.creditsPackageConfirmTitle,
      message: l10n.creditsPackageConfirmMessage(product.price, creditsLabel),
      confirmLabel: l10n.creditsPackageConfirmAction,
    );
    if (confirmed != true || !context.mounted) return;

    try {
      await ref
          .read(storeIapCtrlProvider.notifier)
          .purchaseConsumable(product: product);
    } catch (e) {
      if (!context.mounted) return;
      showPurchaseErrorNotice(
        context,
        e,
        l10n,
        fallback: l10n.creditsPackagePurchaseFailed,
      );
    }
  }

  String _skuLabel(AppLocalizations l10n, IapConsumableSku sku) {
    return switch (sku.packageId) {
      'credits_starter' => l10n.creditsPackageTierStarter,
      'credits_standard' => l10n.creditsPackageTierStandard,
      'credits_pro' => l10n.creditsPackageTierPro,
      _ => sku.packageId,
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final locale = Localizations.localeOf(context).toString();
    final number = cachedDecimalPattern(locale);
    final storeMode = MembershipActions.current().storeIap;
    final summaryAsync = ref.watch(creditsSummaryProvider);
    final busy = storeMode
        ? ref.watch(storeIapCtrlProvider.select((s) => s.busy))
        : ref.watch(creditsPackagePurchaseCtrlProvider).isLoading;

    return EnjoyCard(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.creditsPackagesTitle,
                      style: tt.titleMedium?.copyWith(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: t.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.creditsPackagesSubtitle,
                      style: tt.bodySmall?.copyWith(
                        fontSize: 13,
                        color: t.ink3,
                      ),
                    ),
                  ],
                ),
                summaryAsync.maybeWhen(
                  data: (s) => Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: ShapeDecoration(
                      color: t.brandSoft,
                      shape: const StadiumBorder(),
                    ),
                    child: Text(
                      l10n.creditsPermanentAvailable(
                        number.format(s.permanentAvailable),
                      ),
                      style: enjoyMonoStyle(
                        context,
                        size: 13,
                        color: t.brandInk,
                      ),
                    ),
                  ),
                  orElse: () => const SizedBox.shrink(),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (storeMode)
              ref
                  .watch(storeProductsProvider)
                  .when(
                    skipLoadingOnReload: true,
                    data: (products) {
                      final tiles = [
                        for (final sku in kIapConsumableSkus)
                          if (products[sku.productId] case final product?)
                            _PackageTile(
                              name: _skuLabel(l10n, sku),
                              credits: number.format(sku.credits),
                              price: product.price,
                              bonusPercent: sku.bonusPercent,
                              recommended: sku.recommended,
                              busy: busy,
                              onBuy: () => unawaited(
                                _buyStore(context, ref, sku, product),
                              ),
                            ),
                      ];
                      if (tiles.isEmpty) {
                        return PlansUnavailableView(
                          onRetry: () => ref.invalidate(storeProductsProvider),
                        );
                      }
                      return _buildTilesGrid(tiles);
                    },
                    loading: () => const Center(child: LoadingIcon(size: 24)),
                    error: (_, _) => PlansUnavailableView(
                      onRetry: () => ref.invalidate(storeProductsProvider),
                    ),
                  )
            else
              ref
                  .watch(creditsPackagesProvider)
                  .when(
                    skipLoadingOnReload: true,
                    data: (packages) => _buildTilesGrid([
                      for (final pkg in packages)
                        _PackageTile(
                          name: pkg.name,
                          credits: number.format(pkg.credits),
                          price: formatCurrencyAmountString(
                            pkg.amount,
                            currency: pkg.currency,
                            locale: locale,
                          ),
                          bonusPercent: pkg.bonusPercent,
                          recommended: pkg.recommended,
                          busy: busy,
                          onBuy: () => _buy(context, ref, pkg),
                        ),
                    ]),
                    loading: () => const Center(child: LoadingIcon(size: 24)),
                    error: (_, _) => const SizedBox.shrink(),
                  ),
          ],
        ),
      ),
    );
  }

  Widget _buildTilesGrid(List<Widget> tiles) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < _kPackageRowMinWidth) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, tile) in tiles.indexed) ...[
                if (i > 0) const SizedBox(height: 12),
                tile,
              ],
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (i, tile) in tiles.indexed) ...[
              if (i > 0) const SizedBox(width: 12),
              Expanded(child: tile),
            ],
          ],
        );
      },
    );
  }
}

const double _kPackageRowMinWidth = 600;

class _PackageTile extends StatelessWidget {
  const _PackageTile({
    required this.credits,
    required this.price,
    required this.busy,
    required this.onBuy,
    this.name,
    this.bonusPercent,
    this.recommended = false,
  });

  final String? name;
  final String credits;
  final String price;
  final int? bonusPercent;
  final bool recommended;
  final bool busy;
  final VoidCallback onBuy;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final hasName = name != null && name!.trim().isNotEmpty;
    final hasBonus = bonusPercent != null && bonusPercent! > 0;
    final hasHeader = hasName || recommended || hasBonus;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: ShapeDecoration(
        color: t.paper,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: recommended ? cs.primary : t.line,
            width: recommended ? 1.5 : 1,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (hasHeader) ...[
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (hasName)
                  Text(
                    name!,
                    style: tt.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: t.ink,
                    ),
                  ),
                if (recommended)
                  EnjoyPillBadge(
                    label: l10n.subscriptionTierCatalogRecommended,
                    fillWidth: true,
                  ),
                if (hasBonus)
                  EnjoyPillBadge(
                    label: l10n.creditsPackageBonusBadge(
                      bonusPercent.toString(),
                    ),
                    fillWidth: true,
                  ),
              ],
            ),
            const SizedBox(height: 10),
          ],
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        credits,
                        maxLines: 1,
                        softWrap: false,
                        style: enjoyDisplayStyle(
                          context,
                          size: 26,
                          color: t.ink,
                          height: 1.1,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      price,
                      style: enjoyMonoStyle(context, size: 12.5, color: t.ink3),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              EnjoyButton.secondary(
                size: EnjoyButtonSize.small,
                onPressed: busy ? null : onBuy,
                child: Text(l10n.creditsPackageBuy),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
