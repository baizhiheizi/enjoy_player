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

part 'paid_membership_card.dart';
part 'plan_summary_strip.dart';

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
    final actionBusy = ref.watch(
      subscriptionPurchaseCtrlProvider.select((s) => s.isLoading),
    );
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
