part of 'subscription_status_card.dart';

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
    final tierName = isLite
        ? l10n.subscriptionTierLiteName
        : l10n.subscriptionTierProName;
    final tierTitle = isLite
        ? l10n.subscriptionTierLiteName
        : l10n.subscriptionProMemberTitle;
    final tierBadge = isLite
        ? l10n.subscriptionTierLiteName
        : l10n.profileSubscriptionPro;

    final notices = <Widget>[
      if (endingSoon)
        Text(
          l10n.subscriptionAutoRenewEndingSoon(tierName),
          style: tt.bodySmall?.copyWith(color: t.ink3),
        ),
      if (isStoreManaged)
        Text(
          l10n.subscriptionStoreManagedMessage(storeName),
          style: tt.bodySmall?.copyWith(color: t.ink3),
        ),
    ];

    final actions = <Widget>[
      if (isStoreManaged && onOpenStoreManagement != null)
        EnjoyButton.secondary(
          onPressed: onOpenStoreManagement,
          child: Text(l10n.subscriptionManageInStore(storeName)),
        ),
      if (onExtend != null)
        EnjoyButton.secondary(
          onPressed: onExtend,
          child: Text(l10n.subscriptionExtend),
        ),
      if (onManageBilling != null)
        EnjoyButton.secondary(
          onPressed: actionBusy ? null : onManageBilling,
          child: Text(l10n.subscriptionManageBilling),
        ),
      if (onCancel != null)
        EnjoyButton.ghost(
          onPressed: actionBusy ? null : onCancel,
          child: Text(
            actionBusy
                ? l10n.subscriptionAutoRenewCancelConfirmAction
                : l10n.subscriptionAutoRenewCancel,
          ),
        ),
    ];

    final Widget? footer = notices.isEmpty && actions.isEmpty
        ? null
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (i, notice) in notices.indexed) ...[
                if (i > 0) SizedBox(height: t.space4),
                notice,
              ],
              if (notices.isNotEmpty && actions.isNotEmpty)
                SizedBox(height: t.space12),
              if (actions.isNotEmpty)
                Wrap(
                  spacing: t.space8,
                  runSpacing: t.space8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: actions,
                ),
            ],
          );

    return _PlanSummaryStrip(
      plan: tierTitle,
      active: status.subscriptionActive,
      expiration: periodDate ?? l10n.subscriptionNeverExpires,
      creditsLabel: creditsLabel,
      trailing: EnjoyPillBadge(
        label: renewing ? l10n.subscriptionAutoRenewOn : tierBadge,
      ),
      footer: footer,
    );
  }
}
