/// Current membership card: tier, renewal, credits — cancel stays low-emphasis.
library;

import 'dart:async';

import 'package:enjoy_player/core/format/cached_date_format.dart';
import 'package:enjoy_player/core/format/cached_number_format.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/editorial_header.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_pill_badge.dart';
import 'package:enjoy_player/core/utils/launch_pay_url.dart';
import 'package:enjoy_player/domain/subscription_tier.dart';
import 'package:enjoy_player/features/subscription/application/membership_actions.dart';
import 'package:enjoy_player/features/subscription/application/subscription_purchase_provider.dart';
import 'package:enjoy_player/features/subscription/application/subscription_status_provider.dart';
import 'package:enjoy_player/features/subscription/domain/auto_renew_billing.dart';
import 'package:enjoy_player/features/subscription/domain/subscription_status.dart';
import 'package:enjoy_player/features/subscription/presentation/credits_failure_actions.dart';
import 'package:enjoy_player/features/subscription/presentation/widgets/auto_renew_plan_sheet.dart';
import 'package:enjoy_player/features/subscription/presentation/widgets/mobile_purchase_unavailable.dart';
import 'package:enjoy_player/features/subscription/presentation/widgets/tier_catalog.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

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
    final tierName = status.isLite
        ? l10n.subscriptionTierLiteName
        : l10n.subscriptionTierProName;
    final dateLabel =
        _formatDate(context, ar.currentPeriodEnd) ??
        _formatDate(context, status.subscriptionExpireDate) ??
        l10n.subscriptionNeverExpires;
    final ok = await showEnjoyConfirmDialog(
      context: context,
      title: l10n.subscriptionAutoRenewCancelConfirmTitle,
      message: l10n.subscriptionAutoRenewCancelConfirmMessage(
        tierName,
        dateLabel,
      ),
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
        l10n.subscriptionAutoRenewCancelSuccess(tierName, dateLabel),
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

  Future<void> _launch(
    BuildContext context,
    WidgetRef ref,
    MembershipAction action,
    String? url,
  ) async {
    final stripe = action == MembershipAction.manageStripe;
    if (!stripe && url == null) return;
    if (stripe && await guardMobilePurchase(context)) return;
    if (!context.mounted) return;
    final l10n = AppLocalizations.of(context)!;
    try {
      if (url == null) {
        await ref
            .read(subscriptionPurchaseCtrlProvider.notifier)
            .openBillingPortal();
      } else {
        await launchPayUrl(url);
      }
      if (stripe && context.mounted) {
        AppNotice.info(context, l10n.subscriptionRedirectingToPayment);
      }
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
    final locale = Localizations.localeOf(context).toString();
    final isPaid = status.isPaidTier;
    final ar = status.autoRenew;
    final actionBusy = ref.watch(
      subscriptionPurchaseCtrlProvider.select((s) => s.isLoading),
    );
    final creditsCount = cachedDecimalPattern(locale)
        .format(status.dailyCreditsLimit);
    final creditsLabel = l10n.subscriptionDailyCredits(creditsCount);

    if (isPaid) {
      final actions = MembershipActions.current().forStatus(status);
      VoidCallback? handler(MembershipAction action) {
        if (!actions.containsKey(action)) return null;
        return () => unawaited(switch (action) {
          MembershipAction.cancelRenewal => _cancel(context, ref, ar!),
          MembershipAction.extendToPro => _extendToPro(context),
          MembershipAction.manageStripe || MembershipAction.manageStore =>
            _launch(context, ref, action, actions[action]),
        });
      }

      return _PaidMembershipCard(
        status: status,
        autoRenew: ar,
        creditsLabel: creditsLabel,
        actionBusy: actionBusy,
        onCancel: handler(MembershipAction.cancelRenewal),
        onExtend: handler(MembershipAction.extendToPro),
        onManageBilling: handler(MembershipAction.manageStripe),
        onOpenStoreManagement: handler(MembershipAction.manageStore),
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
