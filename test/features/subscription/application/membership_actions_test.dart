import 'package:enjoy_player/features/subscription/application/membership_actions.dart';
import 'package:enjoy_player/core/application/app_links.dart';
import 'package:enjoy_player/core/platform/subscription_purchase_capability.dart';
import 'package:enjoy_player/features/subscription/domain/subscription_tier.dart';
import 'package:enjoy_player/features/subscription/domain/auto_renew_billing.dart';
import 'package:enjoy_player/features/subscription/domain/subscription_status.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const external = MembershipActions(PurchaseChannel.externalCheckout);
  const store = MembershipActions(PurchaseChannel.storeIap);
  SubscriptionStatus status({
    String? provider,
    String? url,
    bool active = true,
    bool ending = false,
  }) => SubscriptionStatus(
    subscriptionActive: active,
    subscriptionTier: SubscriptionTier.pro,
    autoRenew: provider == null
        ? null
        : AutoRenewBilling(
            active: true,
            provider: provider,
            status: 'active',
            autoRenew: true,
            cancelAtPeriodEnd: ending,
            tier: 'pro',
            interval: 'year',
            managementUrl: url,
          ),
  );
  test('prepaid and Stripe actions follow channel and renewal status', () {
    expect(external.forStatus(status(active: false)), isEmpty);
    expect(external.forStatus(status()).keys, [MembershipAction.extendToPro]);
    expect(store.forStatus(status()), isEmpty);
    final stripe = status(provider: 'stripe');
    expect(external.forStatus(stripe), {
      MembershipAction.manageStripe: null,
      MembershipAction.cancelRenewal: null,
    });
    expect(store.forStatus(stripe).keys, [MembershipAction.cancelRenewal]);
    expect(
      external.forStatus(
        status(
          provider: 'stripe',
          ending: true,
          url: 'https://billing.stripe.com/portal',
        ),
      ),
      {
        MembershipAction.extendToPro: null,
        MembershipAction.manageStripe: 'https://billing.stripe.com/portal',
      },
    );
  });
  for (final (provider, host, fallback) in [
    ('apple', 'apps.apple.com', kAppleManageSubscriptionsUrl),
    ('google_play', 'play.google.com', kGooglePlayManageSubscriptionsUrl),
  ]) {
    test('$provider management accepts only its HTTPS origin', () {
      final valid = 'https://$host/subscriptions?plan=year';
      for (final policy in [store, external]) {
        expect(policy.forStatus(status(provider: provider, url: valid)), {
          MembershipAction.manageStore: valid,
        });
        for (final url in [
          null,
          '',
          'not a url',
          'http://$host/',
          'https://$host.attacker.test/',
          'https://$host@attacker.test/',
          'https://user@$host/',
          'https://$host:8080/',
          provider == 'apple'
              ? 'https://play.google.com/'
              : 'https://apps.apple.com/',
        ]) {
          expect(policy.forStatus(status(provider: provider, url: url)), {
            MembershipAction.manageStore: fallback,
          }, reason: url);
        }
      }
    });
  }
}
