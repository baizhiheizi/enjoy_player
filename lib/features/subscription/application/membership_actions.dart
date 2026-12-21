import 'package:enjoy_player/core/application/app_links.dart';
import 'package:enjoy_player/core/platform/subscription_purchase_capability.dart';
import 'package:enjoy_player/features/subscription/domain/auto_renew_billing.dart';
import 'package:enjoy_player/features/subscription/domain/subscription_status.dart';

enum MembershipAction { manageStore, extendToPro, manageStripe, cancelRenewal }

final class MembershipActions {
  const MembershipActions(this.channel);
  factory MembershipActions.current() =>
      MembershipActions(resolvePurchaseChannel());
  final PurchaseChannel channel;
  bool get storeIap => channel == PurchaseChannel.storeIap;
  bool get externalCheckout => channel == PurchaseChannel.externalCheckout;

  Map<MembershipAction, String?> forStatus(SubscriptionStatus status) {
    if (!status.isPaidTier) return const {};
    final plan = status.autoRenew;
    return {
      if (plan != null && plan.isStoreManaged)
        MembershipAction.manageStore: _storeUrl(plan),
      if (externalCheckout &&
          !status.hasActiveAutoRenewPlan &&
          !status.hasActiveStoreManagedPlan)
        MembershipAction.extendToPro: null,
      if (externalCheckout &&
          plan != null &&
          plan.provider == 'stripe' &&
          plan.active)
        MembershipAction.manageStripe: plan.managementUrl?.isNotEmpty == true
            ? plan.managementUrl
            : null,
      if (plan != null && plan.isCancelable)
        MembershipAction.cancelRenewal: null,
    };
  }

  String _storeUrl(AutoRenewBilling plan) {
    final apple = plan.provider == 'apple';
    final expectedHost = apple ? 'apps.apple.com' : 'play.google.com';
    final candidate = plan.managementUrl;
    final uri = candidate == null ? null : Uri.tryParse(candidate);
    if (uri != null &&
        uri.isScheme('https') &&
        uri.hasAuthority &&
        uri.host == expectedHost &&
        uri.userInfo.isEmpty &&
        uri.port == 443) {
      return candidate!;
    }
    return apple
        ? kAppleManageSubscriptionsUrl
        : kGooglePlayManageSubscriptionsUrl;
  }
}
