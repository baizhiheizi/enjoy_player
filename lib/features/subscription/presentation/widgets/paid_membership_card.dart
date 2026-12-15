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
          expiration: periodDate ?? l10n.subscriptionNeverExpires,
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
