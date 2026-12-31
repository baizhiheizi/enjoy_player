/// Subscription management: membership, plans, credits, and balance → credits.
///
/// Composed of three sections below the status card:
///   - [TierCatalog] — unified Free / Pro tier cards with Monthly / Yearly
///     toggle. The Pro card CTA opens [showUnifiedPurchaseSheet] with the
///     selected interval.
///   - [BalanceToCredits] — discoverable card for users with legacy USD
///     balance to convert into permanent credits (replaces the retired
///     "Use balance" path that used to live inside the prepaid flow).
///   - [CreditsPackagesSection] — one-time permanent credits top-ups.
library;

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/layout/enjoy_page_kind.dart';
import 'package:enjoy_player/core/routing/route_paths.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_page.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_refresh_indicator.dart';
import 'package:enjoy_player/core/theme/widgets/error_state.dart';
import 'package:enjoy_player/core/theme/widgets/skeleton.dart';
import 'package:enjoy_player/domain/subscription_tier.dart';
import 'package:enjoy_player/features/auth/presentation/widgets/auth_required_callout.dart';
import 'package:enjoy_player/features/auth/presentation/widgets/signed_in_gate.dart';
import 'package:enjoy_player/features/subscription/application/credits_refresh_hooks.dart';
import 'package:enjoy_player/features/subscription/application/membership_actions.dart';
import 'package:enjoy_player/features/subscription/application/subscription_status_provider.dart';
import 'package:enjoy_player/features/subscription/presentation/widgets/auto_renew_plan_sheet.dart';
import 'package:enjoy_player/features/subscription/presentation/widgets/balance_to_credits.dart';
import 'package:enjoy_player/features/subscription/presentation/widgets/mobile_purchase_unavailable.dart';
import 'package:enjoy_player/features/subscription/presentation/widgets/subscription_status_card.dart';
import 'package:enjoy_player/features/subscription/presentation/widgets/tier_catalog.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class SubscriptionScreen extends ConsumerStatefulWidget {
  const SubscriptionScreen({super.key});

  @override
  ConsumerState<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends ConsumerState<SubscriptionScreen> {
  Future<void> _refresh() async {
    final creditsHook = ref.read(creditsWalletHookProvider);
    ref.invalidate(subscriptionStatusProvider);
    creditsHook?.invalidatePackages();
    creditsHook?.invalidateSummary();
    await ref.read(subscriptionStatusProvider.future);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return EnjoyPage(
      kind: EnjoyPageKind.hub,
      title: l10n.subscriptionTitle,
      showBack: true,
      body: (context, metrics) => SignedInGate(
        surface: AuthRequiredSurface.subscription,
        loading: const SkeletonSettingsList(rowCount: 6),
        builder: (context, _) =>
            _SubscriptionBody(onRefresh: _refresh, metrics: metrics),
      ),
    );
  }
}

class _SubscriptionBody extends ConsumerWidget {
  const _SubscriptionBody({required this.onRefresh, required this.metrics});

  final Future<void> Function() onRefresh;
  final EnjoyPageMetrics metrics;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final statusAsync = ref.watch(subscriptionStatusViewProvider);
    final pad = metrics.padding(top: t.space16, bottom: t.space32);

    return EnjoyRefreshIndicator(
      onRefresh: onRefresh,
      child: statusAsync.when(
        skipLoadingOnReload: true,
        data: (status) {
          final externalCheckout = MembershipActions.current().externalCheckout;
          return ListView(
            padding: pad,
            children: [
              SubscriptionStatusCard(status: status),
              SizedBox(height: t.space24),
              TierCatalog(
                status: status,
                onChoosePaid: (tier, interval) =>
                    _openUnifiedPurchase(context, tier, interval),
              ),
              if (externalCheckout) ...[
                SizedBox(height: t.space20),
                const BalanceToCredits(),
              ],
              SizedBox(height: t.space20),
              const _PackagesLinkCard(),
            ],
          );
        },
        loading: () => SkeletonTickerHost(
          child: ListView(
            padding: pad,
            children: [
              Skeleton.line(
                width: double.infinity,
                height: 112,
                borderRadius: BorderRadius.circular(t.radiusCard),
              ),
              SizedBox(height: t.space16),
              Skeleton.line(
                width: double.infinity,
                height: 160,
                borderRadius: BorderRadius.circular(t.radiusCard),
              ),
              SizedBox(height: t.space16),
              Skeleton.line(
                width: double.infinity,
                height: 280,
                borderRadius: BorderRadius.circular(t.radiusCard),
              ),
            ],
          ),
        ),
        error: (e, _) => CustomScrollView(
          slivers: [
            SliverPadding(
              padding: pad,
              sliver: SliverFillRemaining(
                hasScrollBody: false,
                child: ErrorState(
                  message:
                      '${l10n.subscriptionErrorLoading}\n${l10n.errorGenericLoadFailed}',
                  onRetry: () => ref.invalidate(subscriptionStatusProvider),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Link card to the Credits screen (the `Subscription` board's footer).
class _PackagesLinkCard extends StatelessWidget {
  const _PackagesLinkCard();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    return EnjoyCard(
      clip: true,
      child: EnjoyPressable(
        onTap: () => context.push(kCreditsRoutePath),
        borderRadius: BorderRadius.circular(t.radiusCard),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.subscriptionPackagesLink,
                      style: tt.titleMedium?.copyWith(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: t.ink,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      l10n.creditsPackagesSubtitle,
                      style: tt.bodySmall?.copyWith(
                        fontSize: 12.5,
                        color: t.ink3,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(EnjoyIcons.chevronRightDirectional, size: 16, color: t.ink3),
            ],
          ),
        ),
      ),
    );
  }
}

/// Opens the unified purchase modal at the chosen catalog tier + interval.
///
/// Surfaces platform-specific affordances (mobile in-app unavailable notice)
/// before delegating to [showUnifiedPurchaseSheet], which itself defaults to
/// the auto-renew path and offers pay-once as a secondary option.
Future<void> _openUnifiedPurchase(
  BuildContext context,
  SubscriptionTier tier,
  CatalogInterval interval,
) async {
  if (await guardMobilePurchase(context)) return;
  if (!context.mounted) return;
  await showUnifiedPurchaseSheet(context, tier: tier, interval: interval);
}
