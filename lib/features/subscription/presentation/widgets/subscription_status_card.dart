/// Current membership card: tier, renewal, credits — cancel stays low-emphasis.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:enjoy_player/core/application/app_links.dart';
import 'package:enjoy_player/core/format/cached_date_format.dart';
import 'package:enjoy_player/core/format/cached_number_format.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/platform/subscription_purchase_capability.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/editorial_header.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_pill_badge.dart';
import 'package:enjoy_player/core/utils/launch_pay_url.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/subscription/application/subscription_purchase_provider.dart';
import 'package:enjoy_player/features/subscription/application/subscription_status_provider.dart';
import 'package:enjoy_player/features/subscription/domain/auto_renew_billing.dart';
import 'package:enjoy_player/features/subscription/domain/subscription_status.dart';
import 'package:enjoy_player/features/subscription/presentation/widgets/auto_renew_plan_sheet.dart';
import 'package:enjoy_player/features/subscription/presentation/widgets/mobile_purchase_unavailable.dart';
import 'package:enjoy_player/features/subscription/presentation/widgets/tier_catalog.dart';
import 'package:enjoy_player/features/subscription/presentation/credits_failure_actions.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

class SubscriptionStatusCard extends ConsumerWidget {
  const SubscriptionStatusCard({required this.status, super.key});

  final SubscriptionStatus status;

  Future<void> _cancel(
    BuildContext context,
    WidgetRef ref,
    AutoRenewBilling ar,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final dateLabel =
        _formatDate(context, ar.currentPeriodEnd) ??
        _formatDate(context, status.subscriptionExpireDate) ??
        l10n.subscriptionNeverExpires;
    final ok = await showEnjoyConfirmDialog(
      context: context,
      title: l10n.subscriptionAutoRenewCancelConfirmTitle,
      message: l10n.subscriptionAutoRenewCancelConfirmMessage(dateLabel),
      confirmLabel: l10n.subscriptionAutoRenewCancelConfirmAction,
      cancelLabel: l10n.subscriptionAutoRenewCancelKeep,
      deemphasizeConfirm: true,
    );
    if (ok != true || !context.mounted) return;
    try {
      await ref
          .read(subscriptionPurchaseCtrlProvider.notifier)
          .cancelAutoRenew();
      ref.invalidate(subscriptionStatusProvider);
      if (!context.mounted) return;
      AppNotice.success(
        context,
        l10n.subscriptionAutoRenewCancelSuccess(dateLabel),
      );
    } catch (e) {
      if (!context.mounted) return;
      showPurchaseErrorNotice(
        context,
        e,
        l10n,
        fallback: l10n.subscriptionAutoRenewCancelFailed,
      );
    }
  }

  Future<void> _extendToPro(BuildContext context) async {
    if (await guardMobilePurchase(context)) return;
    if (!context.mounted) return;
    await showUnifiedPurchaseSheet(
      context,
      tier: SubscriptionTier.pro,
      interval: CatalogInterval.year,
    );
  }

  Future<void> _manageBilling(
    BuildContext context,
    WidgetRef ref,
    AutoRenewBilling ar,
  ) async {
    if (await guardMobilePurchase(context)) return;
    if (!context.mounted) return;
    final l10n = AppLocalizations.of(context)!;
    try {
      final managementUrl = ar.managementUrl;
      if (managementUrl != null && managementUrl.isNotEmpty) {
        await launchPayUrl(managementUrl);
      } else {
        await ref
            .read(subscriptionPurchaseCtrlProvider.notifier)
            .openBillingPortal();
      }
      if (!context.mounted) return;
      AppNotice.info(context, l10n.subscriptionRedirectingToPayment);
    } catch (e) {
      if (!context.mounted) return;
      showPurchaseErrorNotice(
        context,
        e,
        l10n,
        fallback: l10n.subscriptionPaymentLaunchFailed,
      );
    }
  }

  Future<void> _openStoreManagement(
    BuildContext context,
    AutoRenewBilling ar,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final isApple = ar.provider == 'apple';
    final fallbackUrl = isApple
        ? kAppleManageSubscriptionsUrl
        : kGooglePlayManageSubscriptionsUrl;
    final expectedHost = isApple ? 'apps.apple.com' : 'play.google.com';
    final candidate = ar.managementUrl;
    final parsed = candidate != null && candidate.isNotEmpty
        ? Uri.tryParse(candidate)
        : null;
    final url =
        parsed != null &&
            parsed.isScheme('https') &&
            parsed.hasAuthority &&
            parsed.host.toLowerCase() == expectedHost
        ? candidate!
        : fallbackUrl;
    try {
      await launchPayUrl(url);
    } catch (e) {
      if (!context.mounted) return;
      showPurchaseErrorNotice(
        context,
        e,
        l10n,
        fallback: l10n.subscriptionPaymentLaunchFailed,
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final isPaid = status.isPaidTier;
    final ar = status.autoRenew;
    final actionBusy = ref.watch(subscriptionPurchaseCtrlProvider).isLoading;
    final externalCheckout =
        resolvePurchaseChannel() == PurchaseChannel.externalCheckout;
    final creditsLabel = l10n.subscriptionDailyCredits(
      cachedDecimalPattern().format(status.dailyCreditsLimit),
    );

    if (isPaid) {
      final canManageStripePortal =
          externalCheckout &&
          ar != null &&
          !ar.isStoreManaged &&
          ar.provider == 'stripe' &&
          ar.active;
      final isStoreManaged = ar != null && ar.isStoreManaged;
      return _PaidMembershipCard(
        status: status,
        autoRenew: ar,
        creditsLabel: creditsLabel,
        actionBusy: actionBusy,
        onCancel: ar != null && ar.isCancelable
            ? () => _cancel(context, ref, ar)
            : null,
        onExtend:
            !externalCheckout ||
                status.hasActiveAutoRenewPlan ||
                status.hasActiveStoreManagedPlan
            ? null
            : () {
                unawaited(_extendToPro(context));
              },
        onManageBilling: canManageStripePortal
            ? () => _manageBilling(context, ref, ar)
            : null,
        onOpenStoreManagement: isStoreManaged
            ? () => _openStoreManagement(context, ar)
            : null,
      );
    }

    return _PlanSummaryStrip(
      plan: l10n.profileSubscriptionFree,
      active: status.subscriptionActive,
      expiration: l10n.subscriptionNeverExpires,
      creditsLabel: creditsLabel,
    );
  }
}

/// Flat four-cell summary card (the `Subscription` board's status strip).
class _PlanSummaryStrip extends StatelessWidget {
  const _PlanSummaryStrip({
    required this.plan,
    required this.active,
    required this.expiration,
    required this.creditsLabel,
    this.trailing,
  });

  final String plan;
  final bool active;
  final String expiration;
  final String creditsLabel;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    return EnjoyCard(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 22),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final cells = <Widget>[
              _SummaryCell(
                overline: l10n.subscriptionSummaryCurrentPlan,
                child: Wrap(
                  spacing: 10,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      plan,
                      style: enjoyDisplayStyle(
                        context,
                        size: 26,
                        color: t.ink,
                        height: 1.2,
                      ),
                    ),
                    ?trailing,
                  ],
                ),
              ),
              _SummaryCell(
                overline: l10n.subscriptionSummaryStatus,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: active ? t.original : t.ink3,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 7),
                    Flexible(
                      child: Text(
                        active
                            ? l10n.subscriptionActive
                            : l10n.subscriptionInactive,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tt.titleMedium?.copyWith(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: t.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              _SummaryCell(
                overline: l10n.subscriptionSummaryExpiration,
                child: Text(
                  expiration,
                  style: tt.titleMedium?.copyWith(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: t.ink,
                  ),
                ),
              ),
              _SummaryCell(
                overline: l10n.subscriptionSummaryDailyCredits,
                child: Text(
                  creditsLabel,
                  style: enjoyMonoStyle(context, size: 15, color: t.ink),
                ),
              ),
            ];
            if (constraints.maxWidth < 560) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (i, cell) in cells.indexed) ...[
                    if (i > 0) const SizedBox(height: 16),
                    cell,
                  ],
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (i, cell) in cells.indexed) ...[
                  if (i > 0) const SizedBox(width: 24),
                  Expanded(child: cell),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SummaryCell extends StatelessWidget {
  const _SummaryCell({required this.overline, required this.child});

  final String overline;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [EnjoyOverline(overline), const SizedBox(height: 14), child],
    );
  }
}

class _PaidMembershipCard extends StatelessWidget {
  const _PaidMembershipCard({
    required this.status,
    required this.autoRenew,
    required this.creditsLabel,
    required this.actionBusy,
    required this.onCancel,
    required this.onExtend,
    required this.onManageBilling,
    required this.onOpenStoreManagement,
  });

  final SubscriptionStatus status;
  final AutoRenewBilling? autoRenew;
  final String creditsLabel;
  final bool actionBusy;
  final VoidCallback? onCancel;
  final VoidCallback? onExtend;
  final VoidCallback? onManageBilling;
  final VoidCallback? onOpenStoreManagement;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final ar = autoRenew;
    final renewing = status.hasActiveAutoRenewPlan;
    final endingSoon = ar != null && ar.cancelAtPeriodEnd;
    final isLite = status.isLite;
    final isStoreManaged = ar != null && ar.isStoreManaged;
    final storeName = ar?.provider == 'apple'
        ? l10n.subscriptionStoreApple
        : l10n.subscriptionStoreGooglePlay;

    final periodDate =
        _formatDate(context, ar?.currentPeriodEnd) ??
        _formatDate(context, status.subscriptionExpireDate);
    final tierTitle = isLite
        ? l10n.subscriptionTierLiteName
        : l10n.subscriptionProMemberTitle;
    final tierBadge = isLite
        ? l10n.subscriptionTierLiteName
        : l10n.profileSubscriptionPro;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PlanSummaryStrip(
          plan: tierTitle,
          active: status.subscriptionActive,
          expiration:
              periodDate ??
              (renewing
                  ? l10n.subscriptionNeverExpires
                  : l10n.subscriptionNeverExpires),
          creditsLabel: creditsLabel,
          trailing: EnjoyPillBadge(
            label: renewing ? l10n.subscriptionAutoRenewOn : tierBadge,
            fillWidth: true,
          ),
        ),
        if (endingSoon)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              l10n.subscriptionAutoRenewEndingSoon,
              style: tt.bodySmall?.copyWith(color: t.ink3),
            ),
          ),
        if (isStoreManaged) ...[
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              l10n.subscriptionStoreManagedMessage(storeName),
              style: tt.bodySmall?.copyWith(color: t.ink3),
            ),
          ),
          if (onOpenStoreManagement != null) ...[
            const SizedBox(height: 12),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: EnjoyButton.secondary(
                onPressed: onOpenStoreManagement,
                child: Text(l10n.subscriptionManageInStore(storeName)),
              ),
            ),
          ],
        ],
        if (onExtend != null) ...[
          const SizedBox(height: 16),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: EnjoyButton.brand(
              onPressed: onExtend,
              child: Text(l10n.subscriptionExtend),
            ),
          ),
        ],
        if (onManageBilling != null) ...[
          const SizedBox(height: 12),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: onExtend == null
                ? EnjoyButton.brand(
                    onPressed: actionBusy ? null : onManageBilling,
                    child: Text(l10n.subscriptionManageBilling),
                  )
                : EnjoyButton.secondary(
                    onPressed: actionBusy ? null : onManageBilling,
                    child: Text(l10n.subscriptionManageBilling),
                  ),
          ),
        ],
        if (onCancel != null) ...[
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: EnjoyButton.ghost(
              onPressed: actionBusy ? null : onCancel,
              child: Text(
                actionBusy
                    ? l10n.subscriptionAutoRenewCancelConfirmAction
                    : l10n.subscriptionAutoRenewCancel,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

String? _formatDate(BuildContext context, String? iso) {
  if (iso == null || iso.isEmpty) return null;
  try {
    final date = DateTime.parse(iso).toLocal();
    final locale = Localizations.localeOf(context).toString();
    return cachedDateFormat('yMMMMd', locale).format(date);
  } catch (_) {
    return iso;
  }
}
